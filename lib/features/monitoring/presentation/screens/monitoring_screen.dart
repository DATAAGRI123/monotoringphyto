import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import '../../../../app_shell.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/polygon_utils.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../parcelles/data/models/parcelle_model.dart';
import '../../../parcelles/presentation/providers/parcelle_provider.dart';
import '../../../ravageurs/presentation/providers/ravageur_provider.dart';
import '../../../users/presentation/providers/user_provider.dart';
import '../../data/models/monitoring_model.dart';
import '../providers/monitoring_provider.dart';
import 'monitoring_map_screen.dart';

class MonitoringScreen extends ConsumerWidget {
  const MonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final surveillancesAsync = ref.watch(surveillancesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(AppStrings.surveillance),
        backgroundColor: AppColors.monitoringColor,
        actions: [
          IconButton(
            icon: const Icon(Icons.map_outlined),
            tooltip: 'Carte de surveillance',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const MonitoringMapScreen()),
            ),
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(surveillancesListProvider)),
        ],
      ),
      body: surveillancesAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(message: e.toString()),
        data: (surveillances) => surveillances.isEmpty
            ? EmptyWidget(
                message: 'Aucune surveillance enregistrée\nAppuyez sur + pour ajouter',
                icon: Icons.monitor_heart_outlined,
                onAction: () => _showForm(context, ref),
                actionLabel: 'Nouvelle surveillance',
              )
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 80),
                itemCount: surveillances.length,
                itemBuilder: (ctx, i) => _SurveillanceCard(
                  surveillance: surveillances[i],
                  onDelete: () => _delete(context, ref, surveillances[i]),
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_monitoring',
        backgroundColor: AppColors.monitoringColor,
        onPressed: () => _showForm(context, ref),
        icon: const Icon(Icons.add_chart),
        label: const Text(AppStrings.nouvelleSurveillance),
      ),
    );
  }

  void _showForm(BuildContext context, WidgetRef ref) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SurveillanceFormScreen(onSaved: () => ref.invalidate(surveillancesListProvider)),
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, SurveillanceModel s) async {
    final id = s.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Supprimer la surveillance',
      content: 'Supprimer cette surveillance ?',
    );
    if (confirm && context.mounted) {
      await ref.read(monitoringRepositoryProvider).delete(id);
      ref.invalidate(surveillancesListProvider);
      if (context.mounted) showSnackBar(context, 'Surveillance supprimée');
    }
  }
}

class _SurveillanceCard extends StatelessWidget {
  final SurveillanceModel surveillance;
  final VoidCallback onDelete;

  const _SurveillanceCard({required this.surveillance, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final intensiteColor = AppColors.intensityColors[surveillance.intensite.clamp(0, 5)];
    final date = surveillance.dateSurveillance != null
        ? DateFormat('dd/MM/yyyy HH:mm').format(DateTime.parse(surveillance.dateSurveillance!))
        : '—';

    return Card(
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: intensiteColor.withValues(alpha: 0.15),
          child: Icon(Icons.pest_control, color: intensiteColor),
        ),
        title: Text(
          surveillance.ravageurNom ?? 'Ravageur inconnu',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text('${surveillance.parcelleRef ?? 'Parcelle inconnue'} • $date'),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IntensityBadge(intensite: surveillance.intensite),
            IconButton(icon: const Icon(Icons.delete, color: AppColors.error, size: 20), onPressed: onDelete),
          ],
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (surveillance.voie != null && surveillance.voie!.isNotEmpty)
                  _DetailRow(Icons.route, 'Voie', surveillance.voie!),
                _DetailRow(Icons.person, 'Agent', surveillance.userNom ?? '—'),
                _DetailRow(
                  Icons.location_on,
                  'Coordonnées',
                  '${surveillance.coordonneesY?.toStringAsFixed(6) ?? '—'}, ${surveillance.coordonneesX?.toStringAsFixed(6) ?? '—'}',
                ),
                if (surveillance.imagePaths.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Photos:', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 80,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: surveillance.imagePaths.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final path = surveillance.imagePaths[i];
                        final hasLocal = path.isNotEmpty && File(path).existsSync();
                        final netUrl = i < surveillance.imageUrls.length
                            ? surveillance.imageUrls[i]
                            : null;
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: hasLocal
                              ? Image.file(File(path), width: 80, height: 80, fit: BoxFit.cover)
                              : netUrl != null
                                  ? Image.network(netUrl, width: 80, height: 80, fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const SizedBox(
                                        width: 80, height: 80,
                                        child: ColoredBox(color: Color(0xFFEEEEEE),
                                          child: Icon(Icons.broken_image, color: Color(0xFF9E9E9E))),
                                      ))
                                  : const SizedBox(
                                      width: 80, height: 80,
                                      child: ColoredBox(color: Color(0xFFEEEEEE),
                                        child: Icon(Icons.broken_image, color: Color(0xFF9E9E9E))),
                                    ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Text('$label: ', style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))),
          ],
        ),
      );
}

// ─── New Surveillance Form ────────────────────────────────────────────────────

class SurveillanceFormScreen extends ConsumerStatefulWidget {
  final VoidCallback onSaved;
  const SurveillanceFormScreen({super.key, required this.onSaved});

  @override
  ConsumerState<SurveillanceFormScreen> createState() => _SurveillanceFormScreenState();
}

class _SurveillanceFormScreenState extends ConsumerState<SurveillanceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _voieCtrl = TextEditingController();
  int _intensite = 0;
  int? _selectedRavageurId;
  ParcelleModel? _detectedParcelle;
  double? _lat, _lng;
  List<String> _imagePaths = [];
  bool _loading = false;
  bool _locating = false;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _detectLocation();
  }

  @override
  void dispose() { _voieCtrl.dispose(); super.dispose(); }

  Future<void> _detectLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) {
        if (mounted) showSnackBar(context, AppStrings.erreurPermission, isError: true);
        setState(() => _locating = false);
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _locating = false;
      });
      await _detectParcelle();
    } catch (e) {
      setState(() => _locating = false);
      if (mounted) showSnackBar(context, '${AppStrings.erreurGPS}: $e', isError: true);
    }
  }

  Future<void> _detectParcelle() async {
    if (_lat == null || _lng == null) return;
    final parcelles = await ref.read(parcelleRepositoryProvider).getAll();
    final point = LatLng(_lat!, _lng!);
    for (final parcelle in parcelles) {
      if (parcelle.polygonPoints.length >= 3 &&
          PolygonUtils.isPointInPolygon(point, parcelle.polygonPoints)) {
        setState(() => _detectedParcelle = parcelle);
        if (mounted) {
          showSnackBar(context, '${AppStrings.parcelleDetectee}: ${parcelle.reference}');
        }
        return;
      }
    }
    if (mounted) showSnackBar(context, AppStrings.aucuneParcelle, isError: false);
  }

  Future<void> _pickImages(ImageSource source) async {
    try {
      if (source == ImageSource.camera) {
        final picked = await _picker.pickImage(source: source, imageQuality: 75, maxWidth: 800);
        if (picked == null) return;
        final permanent = await StorageService.persistImage(picked.path, subfolder: 'photos/surveillances');
        if (permanent != null) setState(() => _imagePaths = [..._imagePaths, permanent]);
      } else {
        final picked = await _picker.pickMultiImage(imageQuality: 75, maxWidth: 800);
        final permanents = <String>[];
        for (final x in picked) {
          final p = await StorageService.persistImage(x.path, subfolder: 'photos/surveillances');
          if (p != null) permanents.add(p);
        }
        if (permanents.isNotEmpty) setState(() => _imagePaths = [..._imagePaths, ...permanents]);
      }
    } catch (e) {
      if (mounted) showSnackBar(context, 'Erreur: $e', isError: true);
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt, color: AppColors.monitoringColor),
              title: const Text(AppStrings.camera),
              onTap: () { Navigator.pop(ctx); _pickImages(ImageSource.camera); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: AppColors.monitoringColor),
              title: const Text(AppStrings.galerie),
              onTap: () { Navigator.pop(ctx); _pickImages(ImageSource.gallery); },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedRavageurId == null) {
      showSnackBar(context, 'Veuillez sélectionner un ravageur', isError: true);
      return;
    }
    setState(() => _loading = true);
    try {
      final auth = ref.read(authProvider);
      final now = DateTime.now().toIso8601String();
      await ref.read(monitoringRepositoryProvider).insert(SurveillanceModel(
        parcelleId: _detectedParcelle?.id,
        ravageurId: _selectedRavageurId,
        userId: auth.currentUser?.id,
        intensite: _intensite,
        voie: _voieCtrl.text.trim(),
        coordonneesX: _lng,
        coordonneesY: _lat,
        dateSurveillance: now,
        imagePaths: _imagePaths,
      ));
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ravageursAsync = ref.watch(ravageursListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.nouvelleSurveillance),
        backgroundColor: AppColors.monitoringColor,
        actions: [
          TextButton.icon(
            onPressed: _loading ? null : _save,
            icon: const Icon(Icons.save, color: Colors.white),
            label: const Text(AppStrings.enregistrer, style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // GPS Card
              Card(
                color: _locating ? AppColors.background : (_lat != null ? AppColors.success.withValues(alpha: 0.1) : AppColors.error.withValues(alpha: 0.1)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _locating ? Icons.location_searching : Icons.my_location,
                            color: _locating ? AppColors.textSecondary : (_lat != null ? AppColors.success : AppColors.error),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _locating ? 'Localisation en cours...' : AppStrings.positionActuelle,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const Spacer(),
                          if (!_locating)
                            TextButton(onPressed: _detectLocation, child: const Text('Actualiser')),
                        ],
                      ),
                      if (_lat != null) ...[
                        const SizedBox(height: 8),
                        Text('Lat: ${_lat!.toStringAsFixed(6)} | Lon: ${_lng!.toStringAsFixed(6)}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      ],
                      if (_locating) const LinearProgressIndicator(),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Detected parcelle
              Card(
                color: _detectedParcelle != null
                    ? AppColors.parcelleColor.withValues(alpha: 0.1)
                    : AppColors.background,
                child: ListTile(
                  leading: Icon(
                    Icons.landscape,
                    color: _detectedParcelle != null ? AppColors.parcelleColor : AppColors.textHint,
                  ),
                  title: Text(
                    _detectedParcelle != null ? 'Parcelle: ${_detectedParcelle!.reference}' : AppStrings.aucuneParcelle,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _detectedParcelle != null ? AppColors.parcelleColor : AppColors.textSecondary,
                    ),
                  ),
                  subtitle: _detectedParcelle?.cultureNom != null
                      ? Text('Culture: ${_detectedParcelle!.cultureNom}')
                      : null,
                ),
              ),
              const SizedBox(height: 16),

              // Ravageur
              ravageursAsync.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, __) => const SizedBox(),
                data: (ravageurs) => DropdownButtonFormField<int>(
                  key: ValueKey(_selectedRavageurId),
                  initialValue: _selectedRavageurId,
                  decoration: const InputDecoration(
                    labelText: AppStrings.ravageur,
                    prefixIcon: Icon(Icons.bug_report_outlined),
                  ),
                  items: ravageurs.map((r) => DropdownMenuItem(value: r.id, child: Text(r.nom))).toList(),
                  onChanged: (v) => setState(() => _selectedRavageurId = v),
                  validator: (v) => v == null ? 'Sélectionner un ravageur' : null,
                ),
              ),
              const SizedBox(height: 16),

              // Intensité
              const Text(AppStrings.intensite, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 8),
              Row(
                children: List.generate(6, (i) {
                  final color = AppColors.intensityColors[i];
                  return Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _intensite = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        height: 40,
                        decoration: BoxDecoration(
                          color: _intensite == i ? color : color.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _intensite == i ? color : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$i',
                            style: TextStyle(
                              color: _intensite == i ? Colors.white : color,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  AppStrings.intensiteLabels[_intensite],
                  style: TextStyle(
                    color: AppColors.intensityColors[_intensite],
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 16),

              // Voie
              TextFormField(
                controller: _voieCtrl,
                decoration: const InputDecoration(
                  labelText: AppStrings.voie,
                  prefixIcon: Icon(Icons.route_outlined),
                  hintText: 'Voie de traitement ou d\'observation',
                ),
              ),
              const SizedBox(height: 16),

              // Images
              const Text(AppStrings.images, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              const SizedBox(height: 8),
              if (_imagePaths.isNotEmpty)
                SizedBox(
                  height: 100,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _imagePaths.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      if (i == _imagePaths.length) {
                        return _AddImageButton(onTap: _showImageSourceDialog);
                      }
                      return Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.file(File(_imagePaths[i]), width: 100, height: 100, fit: BoxFit.cover),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () => setState(() => _imagePaths.removeAt(i)),
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(color: AppColors.error, shape: BoxShape.circle),
                                child: const Icon(Icons.close, color: Colors.white, size: 14),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                )
              else
                _AddImageButton(onTap: _showImageSourceDialog, large: true),
              const SizedBox(height: 32),

              ElevatedButton.icon(
                onPressed: _loading ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.monitoringColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                icon: const Icon(Icons.save),
                label: _loading
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text(AppStrings.enregistrer, style: TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddImageButton extends StatelessWidget {
  final VoidCallback onTap;
  final bool large;
  const _AddImageButton({required this.onTap, this.large = false});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: large ? double.infinity : 100,
          height: large ? 80 : 100,
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.divider, style: BorderStyle.solid),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_a_photo, color: AppColors.textHint),
              if (large) const SizedBox(height: 4),
              if (large) const Text(AppStrings.ajouterImages, style: TextStyle(color: AppColors.textHint, fontSize: 12)),
            ],
          ),
        ),
      );
}
