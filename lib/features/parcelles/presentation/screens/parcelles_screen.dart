import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../../app_shell.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/polygon_utils.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../data/models/parcelle_model.dart';
import '../providers/parcelle_provider.dart';
import 'parcelle_form_screen.dart';

enum _TileType { standard, satellite, terrain }

extension _TileTypeExt on _TileType {
  String get label {
    switch (this) {
      case _TileType.standard:   return 'Standard';
      case _TileType.satellite:  return 'Satellite';
      case _TileType.terrain:    return 'Terrain';
    }
  }

  IconData get icon {
    switch (this) {
      case _TileType.standard:   return Icons.map;
      case _TileType.satellite:  return Icons.satellite_alt;
      case _TileType.terrain:    return Icons.terrain;
    }
  }

  String get url {
    switch (this) {
      case _TileType.standard:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
      case _TileType.satellite:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case _TileType.terrain:
        return 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
    }
  }

  int get maxNativeZoom {
    switch (this) {
      case _TileType.standard:  return 19;
      case _TileType.satellite: return 18;
      case _TileType.terrain:   return 16;
    }
  }
}

class ParcellesScreen extends ConsumerStatefulWidget {
  const ParcellesScreen({super.key});

  @override
  ConsumerState<ParcellesScreen> createState() => _ParcellesScreenState();
}

class _ParcellesScreenState extends ConsumerState<ParcellesScreen> {
  final _mapController = MapController();
  bool _showMap = true;

  @override
  Widget build(BuildContext context) {
    final parcellesAsync = ref.watch(parcellesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(AppStrings.parcelles),
        actions: [
          IconButton(
            icon: Icon(_showMap ? Icons.list : Icons.map),
            tooltip: _showMap ? 'Vue liste' : 'Vue carte',
            onPressed: () => setState(() => _showMap = !_showMap),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(parcellesListProvider),
          ),
        ],
      ),
      body: parcellesAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(message: e.toString()),
        data: (parcelles) => _showMap
            ? _MapView(
                parcelles: parcelles,
                mapController: _mapController,
                onEdit: (p) => _openForm(context, parcelle: p),
              )
            : _ListView(
                parcelles: parcelles,
                onEdit: (p) => _openForm(context, parcelle: p),
                onDelete: (p) => _delete(context, p),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_parcelles',
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_location_alt),
        label: const Text('Nouvelle parcelle'),
      ),
    );
  }

  void _openForm(BuildContext context, {ParcelleModel? parcelle}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ParcelleFormScreen(
          parcelle: parcelle,
          onSaved: () => ref.invalidate(parcellesListProvider),
        ),
      ),
    );
  }

  Future<void> _delete(BuildContext context, ParcelleModel p) async {
    final id = p.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(
      context,
      title: AppStrings.supprimerParcelle,
      content: 'Supprimer la parcelle "${p.reference}" ?',
    );
    if (confirm && context.mounted) {
      await ref.read(parcelleRepositoryProvider).delete(id);
      ref.invalidate(parcellesListProvider);
      if (context.mounted) showSnackBar(context, 'Parcelle supprimée');
    }
  }
}

class _MapView extends StatefulWidget {
  final List<ParcelleModel> parcelles;
  final MapController mapController;
  final void Function(ParcelleModel) onEdit;

  const _MapView({required this.parcelles, required this.mapController, required this.onEdit});

  @override
  State<_MapView> createState() => _MapViewState();
}

class _MapViewState extends State<_MapView> {
  _TileType _tileType = _TileType.satellite;
  bool _locating = false;
  LatLng? _myLocation;

  void _zoomIn() {
    try {
      final cam = widget.mapController.camera;
      if (cam.zoom < 21) {
        widget.mapController.move(cam.center, cam.zoom + 1);
      }
    } catch (_) {}
  }

  void _zoomOut() {
    try {
      final cam = widget.mapController.camera;
      widget.mapController.move(cam.center, cam.zoom - 1);
    } catch (_) {}
  }

  Future<void> _goToMyLocation() async {
    setState(() => _locating = true);
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
      final loc = LatLng(pos.latitude, pos.longitude);
      final zoom = widget.mapController.camera.zoom;
      widget.mapController.move(loc, zoom < 15 ? 15 : zoom);
      if (mounted) setState(() => _myLocation = loc);
    } catch (_) {
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _showParcelleInfo(BuildContext context, ParcelleModel p) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p.reference, style: Theme.of(context).textTheme.titleLarge),
                ),
                IconButton(
                  icon: const Icon(Icons.edit, color: AppColors.primary),
                  tooltip: 'Modifier la parcelle',
                  onPressed: () {
                    Navigator.pop(context);
                    widget.onEdit(p);
                  },
                ),
              ],
            ),
            const Divider(),
            _InfoRow(Icons.landscape, 'Superficie', '${p.superficie?.toStringAsFixed(2) ?? '—'} ha'),
            _InfoRow(Icons.eco, 'Culture', p.cultureNom ?? '—'),
            _InfoRow(Icons.grain, 'Variété', p.varieteNom ?? '—'),
            _InfoRow(Icons.nature, 'Plants', '${p.nombrePlants ?? '—'}'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final center = widget.parcelles.isNotEmpty &&
            widget.parcelles.first.polygonPoints.isNotEmpty
        ? PolygonUtils.calculateCentroid(widget.parcelles.first.polygonPoints)
        : const LatLng(33.9716, -6.8498);

    return Stack(
      children: [
        FlutterMap(
          mapController: widget.mapController,
          options: MapOptions(
            initialCenter: center,
            initialZoom: 13,
            maxZoom: 21,
            onTap: (_, latLng) {
              for (final p in widget.parcelles) {
                if (p.polygonPoints.length >= 3 &&
                    PolygonUtils.isPointInPolygon(latLng, p.polygonPoints)) {
                  _showParcelleInfo(context, p);
                  break;
                }
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate: _tileType.url,
              userAgentPackageName: 'com.phytomonitor.app',
              maxNativeZoom: _tileType.maxNativeZoom,
              maxZoom: 21,
            ),
            PolygonLayer(
              polygons: widget.parcelles
                  .where((p) => p.polygonPoints.length >= 3)
                  .map((p) {
                final color = Color(p.displayColorValue);
                return Polygon(
                  points: p.polygonPoints,
                  color: color.withValues(alpha: 0.55),
                  isFilled: true,
                  borderColor: color,
                  borderStrokeWidth: 2.5,
                );
              }).toList(),
            ),
            MarkerLayer(
              markers: widget.parcelles
                  .where((p) => p.polygonPoints.length >= 3)
                  .map((p) {
                final centroid = PolygonUtils.calculateCentroid(p.polygonPoints);
                return Marker(
                  point: centroid,
                  width: 130,
                  height: 28,
                  child: Center(
                    child: Text(
                      p.reference,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        shadows: [
                          Shadow(color: Colors.black87, blurRadius: 4, offset: Offset(0, 1)),
                          Shadow(color: Colors.black87, blurRadius: 4),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            // Marqueur position actuelle
            if (_myLocation != null)
              MarkerLayer(
                markers: [
                  Marker(
                    point: _myLocation!,
                    width: 22,
                    height: 22,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2.5),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),

        // ── Boutons de contrôle de la carte ──────────────────────────────
        Positioned(
          right: 12,
          top: 12,
          child: Column(
            children: [
              // 1 — Type de carte
              _buildMapTypeButton(),
              const SizedBox(height: 8),
              // 2 — Zoom avant
              _MapCtrlButton(
                icon: Icons.add,
                tooltip: 'Zoom avant',
                onTap: _zoomIn,
              ),
              const SizedBox(height: 4),
              // 2 — Zoom arrière
              _MapCtrlButton(
                icon: Icons.remove,
                tooltip: 'Zoom arrière',
                onTap: _zoomOut,
              ),
              const SizedBox(height: 8),
              // 3 — Ma position
              _MapCtrlButton(
                icon: _locating ? Icons.location_searching : Icons.my_location,
                tooltip: 'Ma position',
                color: _locating ? AppColors.textSecondary : AppColors.primary,
                onTap: _locating ? null : _goToMyLocation,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapTypeButton() {
    return PopupMenuButton<_TileType>(
      initialValue: _tileType,
      tooltip: 'Type de carte',
      onSelected: (type) => setState(() => _tileType = type),
      itemBuilder: (_) => _TileType.values
          .map((type) => PopupMenuItem<_TileType>(
                value: type,
                child: Row(
                  children: [
                    Icon(type.icon,
                        size: 18,
                        color: _tileType == type
                            ? AppColors.primary
                            : AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Text(type.label,
                        style: TextStyle(
                            color: _tileType == type ? AppColors.primary : null,
                            fontWeight: _tileType == type
                                ? FontWeight.bold
                                : FontWeight.normal)),
                  ],
                ),
              ))
          .toList(),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 4)],
        ),
        padding: const EdgeInsets.all(10),
        child: const Icon(Icons.layers, color: AppColors.primary, size: 22),
      ),
    );
  }
}

class _MapCtrlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final Color color;

  const _MapCtrlButton({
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
                  color: onTap == null ? AppColors.textHint : color, size: 22),
            ),
          ),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 12),
            Text('$label: ', style: const TextStyle(color: AppColors.textSecondary)),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _ListView extends StatelessWidget {
  final List<ParcelleModel> parcelles;
  final Function(ParcelleModel) onEdit;
  final Function(ParcelleModel) onDelete;

  const _ListView({required this.parcelles, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (parcelles.isEmpty) {
      return const EmptyWidget(
        message: 'Aucune parcelle enregistrée\nAppuyez sur + pour ajouter une parcelle',
        icon: Icons.map_outlined,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 80),
      itemCount: parcelles.length,
      itemBuilder: (ctx, i) {
        final p = parcelles[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: AppColors.parcelleColor.withValues(alpha: 0.15),
              child: const Icon(Icons.landscape, color: AppColors.parcelleColor),
            ),
            title: Text(p.reference, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (p.cultureNom != null) Text('Culture: ${p.cultureNom}'),
                Text('Superficie: ${p.superficie?.toStringAsFixed(2) ?? '—'} ha'),
              ],
            ),
            isThreeLine: p.cultureNom != null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(icon: const Icon(Icons.edit, color: AppColors.primary), onPressed: () => onEdit(p)),
                IconButton(icon: const Icon(Icons.delete, color: AppColors.error), onPressed: () => onDelete(p)),
              ],
            ),
          ),
        );
      },
    );
  }
}
