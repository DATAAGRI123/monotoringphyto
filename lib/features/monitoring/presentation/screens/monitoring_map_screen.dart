import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../../../app_shell.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/polygon_utils.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../cultures/presentation/providers/culture_provider.dart';
import '../../../parcelles/data/models/parcelle_model.dart';
import '../../../parcelles/presentation/providers/parcelle_provider.dart';
import '../../../ravageurs/presentation/providers/ravageur_provider.dart';
import '../../../users/presentation/providers/user_provider.dart';
import '../../data/models/monitoring_model.dart';
import '../providers/monitoring_provider.dart';

// ── Helpers ──────────────────────────────────────────────────────────────────

Color _intensityColor(int v) {
  switch (v.clamp(0, 5)) {
    case 0:  return Colors.grey;
    case 1:  return Colors.green;
    case 2:  return const Color(0xFFCDDC39);
    case 3:  return Colors.orange;
    case 4:  return Colors.deepOrange;
    default: return Colors.red;
  }
}

String _intensityLabel(int v) {
  switch (v.clamp(0, 5)) {
    case 0:  return 'Aucun';
    case 1:  return 'Faible';
    case 2:  return 'Modéré';
    case 3:  return 'Élevé';
    case 4:  return 'Très élevé';
    default: return 'Critique';
  }
}

final _dateFmt  = DateFormat('dd/MM/yy');
final _dateFmt2 = DateFormat('dd/MM/yyyy');

// ── View mode ─────────────────────────────────────────────────────────────────

enum _ViewMode { points, polygones, deuxInclus }

extension _ViewModeExt on _ViewMode {
  String get label {
    switch (this) {
      case _ViewMode.points:      return 'Points';
      case _ViewMode.polygones:   return 'Polygones';
      case _ViewMode.deuxInclus:  return 'Les deux';
    }
  }
  IconData get icon {
    switch (this) {
      case _ViewMode.points:      return Icons.location_on_outlined;
      case _ViewMode.polygones:   return Icons.layers_outlined;
      case _ViewMode.deuxInclus:  return Icons.map_outlined;
    }
  }
  bool get showPoints    => this == _ViewMode.points    || this == _ViewMode.deuxInclus;
  bool get showPolygones => this == _ViewMode.polygones || this == _ViewMode.deuxInclus;
}

// ── Screen ───────────────────────────────────────────────────────────────────

class MonitoringMapScreen extends ConsumerStatefulWidget {
  const MonitoringMapScreen({super.key});

  @override
  ConsumerState<MonitoringMapScreen> createState() => _MonitoringMapScreenState();
}

class _MonitoringMapScreenState extends ConsumerState<MonitoringMapScreen> {
  final _mapController = MapController();
  bool _locating = false;

  // Filters
  DateTime?  _dateDebut;
  DateTime?  _dateFin;
  int?       _filterRavageurId;
  int?       _filterCultureId;
  int?       _filterUserId;
  _ViewMode  _viewMode = _ViewMode.deuxInclus;

  bool get _hasFilter =>
      _dateDebut != null || _dateFin != null ||
      _filterRavageurId != null || _filterCultureId != null || _filterUserId != null;

  void _clearFilters() => setState(() {
    _dateDebut = _dateFin = null;
    _filterRavageurId = _filterCultureId = _filterUserId = null;
  });

  List<SurveillanceModel> _applyFilters(List<SurveillanceModel> all) {
    return all.where((s) {
      if (_filterRavageurId != null && s.ravageurId != _filterRavageurId) return false;
      if (_filterCultureId  != null && s.cultureId  != _filterCultureId)  return false;
      if (_filterUserId     != null && s.userId      != _filterUserId)     return false;
      if (_dateDebut != null || _dateFin != null) {
        final d = s.dateSurveillance != null
            ? DateTime.tryParse(s.dateSurveillance!) : null;
        if (d == null) return false;
        if (_dateDebut != null && d.isBefore(_dateDebut!)) return false;
        if (_dateFin   != null && d.isAfter(_dateFin!.add(const Duration(days: 1)))) return false;
      }
      return true;
    }).toList();
  }

  /// Calcule la moyenne d'intensité des surveillances filtrées pour chaque parcelle.
  Map<int, double> _avgIntensityByParcelle(List<SurveillanceModel> filtered) {
    final Map<int, List<int>> byParcelle = {};
    for (final s in filtered) {
      if (s.parcelleId == null) continue;
      byParcelle.putIfAbsent(s.parcelleId!, () => []).add(s.intensite);
    }
    return byParcelle.map(
      (id, vals) => MapEntry(id, vals.reduce((a, b) => a + b) / vals.length),
    );
  }

  // ── Date pickers ───────────────────────────────────────────────────────────

  Future<void> _pickDate(bool isDebut) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: (isDebut ? _dateDebut : _dateFin) ?? now,
      firstDate: DateTime(2020),
      lastDate: now,
      locale: const Locale('fr'),
    );
    if (picked == null) return;
    setState(() {
      if (isDebut) {
        _dateDebut = picked;
        if (_dateFin != null && _dateFin!.isBefore(picked)) _dateFin = null;
      } else {
        _dateFin = picked;
        if (_dateDebut != null && _dateDebut!.isAfter(picked)) _dateDebut = null;
      }
    });
  }

  // ── Generic picker bottom-sheet ────────────────────────────────────────────

  Future<void> _pickFromList<T>({
    required String title,
    required List<T> items,
    required String Function(T) labelOf,
    required int? Function(T) idOf,
    required int? currentId,
    required void Function(int?) onSelect,
  }) async {
    await showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Row(children: [
                Text(title,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const Spacer(),
                if (currentId != null)
                  TextButton(
                    onPressed: () { onSelect(null); Navigator.pop(context); },
                    child: const Text('Effacer'),
                  ),
              ]),
            ),
            const Divider(height: 1),
            ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.4),
              child: ListView(
                shrinkWrap: true,
                children: items.map((item) {
                  final id = idOf(item);
                  return ListTile(
                    title: Text(labelOf(item)),
                    trailing: currentId == id
                        ? const Icon(Icons.check, color: AppColors.primary)
                        : null,
                    onTap: () { onSelect(id); Navigator.pop(context); },
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── GPS ────────────────────────────────────────────────────────────────────

  Future<void> _goToMyLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 15));
      final z = _mapController.camera.zoom;
      _mapController.move(LatLng(pos.latitude, pos.longitude), z < 15 ? 15 : z);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  // ── Detail bottom-sheet ────────────────────────────────────────────────────

  void _showSurveillanceDetail(SurveillanceModel s) {
    final bc = _intensityColor(s.intensite);
    final hasPhoto =
        s.ravageurPhotoPath != null && File(s.ravageurPhotoPath!).existsSync();
    final dateStr = s.dateSurveillance != null
        ? _dateFmt2.format(DateTime.parse(s.dateSurveillance!))
        : '—';

    showModalBottomSheet(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: bc, width: 3)),
                child: ClipOval(
                  child: hasPhoto
                      ? Image.file(File(s.ravageurPhotoPath!), fit: BoxFit.cover)
                      : Container(
                          color: bc.withValues(alpha: 0.15),
                          child: Icon(Icons.bug_report, color: bc, size: 28)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.ravageurNom ?? 'Ravageur inconnu',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16)),
                    Row(children: [
                      Container(
                          width: 10, height: 10,
                          decoration:
                              BoxDecoration(color: bc, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Text('${_intensityLabel(s.intensite)} (${s.intensite})',
                          style: TextStyle(
                              color: bc,
                              fontWeight: FontWeight.w600,
                              fontSize: 13)),
                    ]),
                  ],
                ),
              ),
            ]),
            const Divider(height: 24),
            _DetailRow(Icons.map_outlined,            'Parcelle', s.parcelleRef ?? '—'),
            _DetailRow(Icons.eco_outlined,            'Culture',  s.cultureNom  ?? '—'),
            _DetailRow(Icons.person_outline,          'Agent',    s.userNom     ?? '—'),
            _DetailRow(Icons.calendar_today_outlined, 'Date',     dateStr),
            if (s.voie != null)
              _DetailRow(Icons.route_outlined, 'Voie', s.voie!),
          ],
        ),
      ),
    );
  }

  void _showParcelleDetail(
      ParcelleModel p, double avgIntensity, List<SurveillanceModel> srvs) {
    final avgRounded = avgIntensity.round();
    final bc = _intensityColor(avgRounded);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.45,
        minChildSize: 0.3,
        maxChildSize: 0.85,
        expand: false,
        builder: (_, controller) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Titre
              Row(children: [
                Container(
                  width: 44, height: 44,
                  decoration: BoxDecoration(
                    color: bc.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(color: bc, width: 2.5),
                  ),
                  child: Icon(Icons.landscape, color: bc, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.reference,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 17)),
                    if (p.cultureNom != null)
                      Text(p.cultureNom!,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 13)),
                  ],
                )),
                // Badge intensité moyenne
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: bc.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: bc.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    children: [
                      Text(avgIntensity.toStringAsFixed(1),
                          style: TextStyle(
                              color: bc,
                              fontWeight: FontWeight.w800,
                              fontSize: 18)),
                      Text('moy.', style: TextStyle(color: bc, fontSize: 10)),
                    ],
                  ),
                ),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                Container(
                  width: 10, height: 10,
                  decoration: BoxDecoration(color: bc, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(
                  'Intensité moyenne : ${_intensityLabel(avgRounded)}',
                  style: TextStyle(
                      color: bc,
                      fontWeight: FontWeight.w600,
                      fontSize: 13),
                ),
                const SizedBox(width: 12),
                Text('${srvs.length} surveillance(s)',
                    style: const TextStyle(
                        color: AppColors.textSecondary, fontSize: 12)),
              ]),
              const Divider(height: 20),
              // Liste des surveillances
              Expanded(
                child: ListView.separated(
                  controller: controller,
                  itemCount: srvs.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final s = srvs[i];
                    final sc = _intensityColor(s.intensite);
                    final dateStr = s.dateSurveillance != null
                        ? _dateFmt2.format(DateTime.parse(s.dateSurveillance!))
                        : '—';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Container(
                        width: 36, height: 36,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: sc, width: 2)),
                        child: ClipOval(
                          child: s.ravageurPhotoPath != null &&
                                  File(s.ravageurPhotoPath!).existsSync()
                              ? Image.file(File(s.ravageurPhotoPath!),
                                  fit: BoxFit.cover)
                              : Container(
                                  color: sc.withValues(alpha: 0.15),
                                  child: Icon(Icons.bug_report,
                                      color: sc, size: 18)),
                        ),
                      ),
                      title: Text(s.ravageurNom ?? '—',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w600)),
                      subtitle: Text(dateStr,
                          style: const TextStyle(fontSize: 11)),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: sc.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _intensityLabel(s.intensite),
                          style: TextStyle(
                              color: sc,
                              fontWeight: FontWeight.w700,
                              fontSize: 11),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final surveillancesAsync = ref.watch(surveillancesListProvider);
    final parcellesAsync     = ref.watch(parcellesListProvider);
    final ravageursAsync     = ref.watch(ravageursListProvider);
    final culturesAsync      = ref.watch(culturesListProvider);
    final usersAsync         = ref.watch(usersListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text('Carte phytosanitaire'),
        backgroundColor: AppColors.monitoringColor,
        actions: [
          if (_hasFilter)
            IconButton(
              icon: const Icon(Icons.filter_alt_off),
              tooltip: 'Effacer les filtres',
              onPressed: _clearFilters,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(surveillancesListProvider);
              ref.invalidate(parcellesListProvider);
            },
          ),
        ],
      ),
      body: surveillancesAsync.when(
        loading: () => const LoadingWidget(),
        error:   (e, _) => ErrorWidget2(message: e.toString()),
        data: (allSurveillances) {
          final filtered    = _applyFilters(allSurveillances);
          final withCoords  = filtered.where(
              (s) => s.coordonneesX != null && s.coordonneesY != null).toList();
          final avgByParc   = _avgIntensityByParcelle(filtered);

          final center = withCoords.isNotEmpty
              ? LatLng(withCoords.first.coordonneesY!, withCoords.first.coordonneesX!)
              : const LatLng(33.9716, -6.8498);

          return Column(
            children: [
              // ── Barre de filtres ─────────────────────────────────────────
              Container(
                color: AppColors.monitoringColor.withValues(alpha: 0.06),
                child: Column(
                  children: [
                    // Ligne 1 : vue mode
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                      child: Row(
                        children: [
                          const Text('Afficher :',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondary)),
                          const SizedBox(width: 8),
                          ..._ViewMode.values.map((mode) {
                            final active = _viewMode == mode;
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _ViewChip(
                                icon: mode.icon,
                                label: mode.label,
                                active: active,
                                onTap: () => setState(() => _viewMode = mode),
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                    // Ligne 2 : filtres données
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                      child: Row(children: [
                        _FilterChip(
                          icon: Icons.date_range,
                          label: _dateDebut != null
                              ? _dateFmt.format(_dateDebut!) : 'Début',
                          active: _dateDebut != null,
                          onTap: () => _pickDate(true),
                          onClear: _dateDebut != null
                              ? () => setState(() => _dateDebut = null) : null,
                        ),
                        const SizedBox(width: 6),
                        _FilterChip(
                          icon: Icons.event,
                          label: _dateFin != null
                              ? _dateFmt.format(_dateFin!) : 'Fin',
                          active: _dateFin != null,
                          onTap: () => _pickDate(false),
                          onClear: _dateFin != null
                              ? () => setState(() => _dateFin = null) : null,
                        ),
                        const SizedBox(width: 6),
                        ravageursAsync.when(
                          loading: () => const SizedBox(),
                          error:   (_, __) => const SizedBox(),
                          data: (ravageurs) {
                            final sel = ravageurs
                                .where((r) => r.id == _filterRavageurId)
                                .firstOrNull;
                            return _FilterChip(
                              icon: Icons.bug_report_outlined,
                              label: sel?.nom ?? 'Ravageur',
                              active: _filterRavageurId != null,
                              onTap: () => _pickFromList(
                                title: 'Filtrer par ravageur',
                                items: ravageurs,
                                labelOf: (r) => r.nom,
                                idOf:    (r) => r.id,
                                currentId: _filterRavageurId,
                                onSelect: (id) =>
                                    setState(() => _filterRavageurId = id),
                              ),
                              onClear: _filterRavageurId != null
                                  ? () => setState(() => _filterRavageurId = null)
                                  : null,
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        culturesAsync.when(
                          loading: () => const SizedBox(),
                          error:   (_, __) => const SizedBox(),
                          data: (cultures) {
                            final sel = cultures
                                .where((c) => c.id == _filterCultureId)
                                .firstOrNull;
                            return _FilterChip(
                              icon: Icons.eco_outlined,
                              label: sel?.nom ?? 'Culture',
                              active: _filterCultureId != null,
                              onTap: () => _pickFromList(
                                title: 'Filtrer par culture',
                                items: cultures,
                                labelOf: (c) => c.nom,
                                idOf:    (c) => c.id,
                                currentId: _filterCultureId,
                                onSelect: (id) =>
                                    setState(() => _filterCultureId = id),
                              ),
                              onClear: _filterCultureId != null
                                  ? () => setState(() => _filterCultureId = null)
                                  : null,
                            );
                          },
                        ),
                        const SizedBox(width: 6),
                        usersAsync.when(
                          loading: () => const SizedBox(),
                          error:   (_, __) => const SizedBox(),
                          data: (users) {
                            final sel = users
                                .where((u) => u.id == _filterUserId)
                                .firstOrNull;
                            return _FilterChip(
                              icon: Icons.person_outline,
                              label: sel?.nom ?? 'Agent',
                              active: _filterUserId != null,
                              onTap: () => _pickFromList(
                                title: 'Filtrer par agent',
                                items: users,
                                labelOf: (u) => u.nom,
                                idOf:    (u) => u.id,
                                currentId: _filterUserId,
                                onSelect: (id) =>
                                    setState(() => _filterUserId = id),
                              ),
                              onClear: _filterUserId != null
                                  ? () => setState(() => _filterUserId = null)
                                  : null,
                            );
                          },
                        ),
                      ]),
                    ),
                  ],
                ),
              ),

              // Résumé
              if (_hasFilter)
                Container(
                  width: double.infinity,
                  color: AppColors.monitoringColor.withValues(alpha: 0.10),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                  child: Text(
                    '${filtered.length} surveillance(s) · '
                    '${avgByParc.length} parcelle(s) concernée(s)',
                    style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.monitoringColor,
                        fontWeight: FontWeight.w600),
                  ),
                ),

              // ── Carte ────────────────────────────────────────────────────
              Expanded(
                child: Stack(
                  children: [
                    parcellesAsync.when(
                      loading: () => const SizedBox(),
                      error:   (_, __) => const SizedBox(),
                      data: (parcelles) => FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                            initialCenter: center, initialZoom: 13),
                        children: [
                          // Tuile satellite
                          TileLayer(
                            urlTemplate:
                                'https://server.arcgisonline.com/ArcGIS/rest/services'
                                '/World_Imagery/MapServer/tile/{z}/{y}/{x}',
                            userAgentPackageName: 'com.phytomonitor.app',
                          ),

                          // ── Polygones parcelles (carte phytosanitaire) ──
                          if (_viewMode.showPolygones)
                            PolygonLayer(
                              polygons: parcelles
                                  .where((p) => p.polygonPoints.length >= 3)
                                  .map((p) {
                                final avg = avgByParc[p.id];
                                final color = avg != null
                                    ? _intensityColor(avg.round())
                                    : Colors.grey.shade400;
                                return Polygon(
                                  points: p.polygonPoints,
                                  color: color.withValues(alpha: 0.45),
                                  isFilled: true,
                                  borderColor: avg != null
                                      ? color
                                      : Colors.grey.shade400,
                                  borderStrokeWidth: 2.0,
                                );
                              }).toList(),
                            ),

                          // ── Labels parcelles ────────────────────────────
                          if (_viewMode.showPolygones)
                            MarkerLayer(
                              markers: parcelles
                                  .where((p) => p.polygonPoints.length >= 3)
                                  .map((p) {
                                final avg = avgByParc[p.id];
                                final color = avg != null
                                    ? _intensityColor(avg.round())
                                    : Colors.grey.shade500;
                                final centroid = PolygonUtils
                                    .calculateCentroid(p.polygonPoints);
                                return Marker(
                                  point: centroid,
                                  width: 140,
                                  height: 44,
                                  child: GestureDetector(
                                    onTap: () {
                                      if (avg == null) return;
                                      final srvs = filtered
                                          .where((s) => s.parcelleId == p.id)
                                          .toList();
                                      _showParcelleDetail(p, avg, srvs);
                                    },
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          p.reference,
                                          textAlign: TextAlign.center,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            shadows: [
                                              Shadow(
                                                  color: Colors.black87,
                                                  blurRadius: 4),
                                            ],
                                          ),
                                        ),
                                        if (avg != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: color.withValues(alpha: 0.85),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                            child: Text(
                                              '⌀ ${avg.toStringAsFixed(1)} · '
                                              '${_intensityLabel(avg.round())}',
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 9,
                                                  fontWeight: FontWeight.w700),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                          // ── Marqueurs points de surveillance ────────────
                          if (_viewMode.showPoints)
                            MarkerLayer(
                              markers: withCoords.map((s) {
                                final bc = _intensityColor(s.intensite);
                                final hasPhoto = s.ravageurPhotoPath != null &&
                                    File(s.ravageurPhotoPath!).existsSync();
                                return Marker(
                                  point: LatLng(
                                      s.coordonneesY!, s.coordonneesX!),
                                  width: 52,
                                  height: 52,
                                  child: GestureDetector(
                                    onTap: () => _showSurveillanceDetail(s),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: bc, width: 3),
                                        boxShadow: const [
                                          BoxShadow(
                                              color: Colors.black45,
                                              blurRadius: 5,
                                              offset: Offset(0, 2)),
                                        ],
                                      ),
                                      child: ClipOval(
                                        child: hasPhoto
                                            ? Image.file(
                                                File(s.ravageurPhotoPath!),
                                                fit: BoxFit.cover)
                                            : Container(
                                                color: bc.withValues(
                                                    alpha: 0.20),
                                                child: Icon(Icons.bug_report,
                                                    color: bc, size: 26)),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),

                    // ── Légende ─────────────────────────────────────────────
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.70),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('Intensité',
                                style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5)),
                            const SizedBox(height: 5),
                            ...List.generate(6, (i) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 12, height: 12,
                                    decoration: BoxDecoration(
                                      color: _intensityColor(i),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(_intensityLabel(i),
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 10)),
                                ],
                              ),
                            )),
                            const Divider(
                                color: Colors.white24, height: 10),
                            Row(children: [
                              Container(
                                width: 12, height: 12,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade400,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text('Non surveillée',
                                  style: TextStyle(
                                      color: Colors.white54, fontSize: 10)),
                            ]),
                          ],
                        ),
                      ),
                    ),

                    // ── Boutons contrôle ────────────────────────────────────
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Column(children: [
                        _MapBtn(
                          icon: Icons.add,
                          tooltip: 'Zoom avant',
                          onTap: () {
                            try {
                              final c = _mapController.camera;
                              _mapController.move(c.center, c.zoom + 1);
                            } catch (_) {}
                          },
                        ),
                        const SizedBox(height: 4),
                        _MapBtn(
                          icon: Icons.remove,
                          tooltip: 'Zoom arrière',
                          onTap: () {
                            try {
                              final c = _mapController.camera;
                              _mapController.move(c.center, c.zoom - 1);
                            } catch (_) {}
                          },
                        ),
                        const SizedBox(height: 8),
                        _MapBtn(
                          icon: _locating
                              ? Icons.location_searching
                              : Icons.my_location,
                          tooltip: 'Ma position',
                          color: _locating
                              ? AppColors.textSecondary
                              : AppColors.primary,
                          onTap: _locating ? null : _goToMyLocation,
                        ),
                      ]),
                    ),

                    if (withCoords.isEmpty && _viewMode.showPoints)
                      Center(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 32),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 14),
                          decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12)),
                          child: Text(
                            _hasFilter
                                ? 'Aucun point de surveillance pour ces filtres'
                                : 'Aucune surveillance avec coordonnées GPS',
                            style: const TextStyle(color: Colors.white),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ── View mode chip ────────────────────────────────────────────────────────────

class _ViewChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _ViewChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.monitoringColor : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? AppColors.monitoringColor
                : Colors.grey.shade300,
          ),
          boxShadow: active
              ? [BoxShadow(
                  color: AppColors.monitoringColor.withValues(alpha: 0.3),
                  blurRadius: 4)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 14,
                color: active ? Colors.white : AppColors.textSecondary),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color:
                        active ? Colors.white : AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

// ── Filter chip ───────────────────────────────────────────────────────────────

class _FilterChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _FilterChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final bg = active ? AppColors.monitoringColor : Colors.white;
    final fg = active ? Colors.white : AppColors.textSecondary;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding:
            EdgeInsets.fromLTRB(10, 6, onClear != null ? 4 : 10, 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active
                ? AppColors.monitoringColor
                : Colors.grey.shade300,
          ),
          boxShadow: active
              ? [BoxShadow(
                  color: AppColors.monitoringColor.withValues(alpha: 0.3),
                  blurRadius: 4)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize: 12,
                    color: fg,
                    fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
            if (onClear != null) ...[
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onClear,
                child: Icon(Icons.close, size: 13, color: fg),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ── Map button ────────────────────────────────────────────────────────────────

class _MapBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color color;

  const _MapBtn({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Material(
          color: Colors.white,
          elevation: 4,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(icon,
                  color: onTap == null ? AppColors.textHint : color,
                  size: 22),
            ),
          ),
        ),
      );
}

// ── Detail row ────────────────────────────────────────────────────────────────

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Icon(icon, size: 17, color: AppColors.monitoringColor),
          const SizedBox(width: 10),
          Text('$label : ',
              style: const TextStyle(
                  color: AppColors.textSecondary, fontSize: 13)),
          Expanded(
            child: Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ]),
      );
}
