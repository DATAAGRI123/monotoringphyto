import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/polygon_utils.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../cultures/data/models/culture_model.dart';
import '../../../cultures/presentation/providers/culture_provider.dart';
import '../../data/models/parcelle_model.dart';
import '../providers/parcelle_provider.dart';

enum _TileType { standard, satellite, terrain }

extension _TileTypeFormExt on _TileType {
  String get label {
    switch (this) {
      case _TileType.standard:  return 'Standard';
      case _TileType.satellite: return 'Satellite';
      case _TileType.terrain:   return 'Terrain';
    }
  }

  IconData get icon {
    switch (this) {
      case _TileType.standard:  return Icons.map;
      case _TileType.satellite: return Icons.satellite_alt;
      case _TileType.terrain:   return Icons.terrain;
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

class ParcelleFormScreen extends ConsumerStatefulWidget {
  final ParcelleModel? parcelle;
  final VoidCallback onSaved;

  const ParcelleFormScreen({super.key, this.parcelle, required this.onSaved});

  @override
  ConsumerState<ParcelleFormScreen> createState() => _ParcelleFormScreenState();
}

class _ParcelleFormScreenState extends ConsumerState<ParcelleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _refCtrl;
  late final TextEditingController _superfCtrl;
  late final TextEditingController _plantsCtrl;

  late List<LatLng> _polygonPoints;
  late int? _selectedCultureId;
  late int? _selectedVarieteId;
  List<VarieteModel> _varietes = [];

  final _mapController = MapController();
  final _mapKey = GlobalKey();
  _TileType _tileType = _TileType.satellite;
  bool _drawingMode = false;
  bool _loading = false;
  bool _locating = false;
  bool _isDraggingPoint = false;
  int? _draggingPointIndex;
  LatLng _mapCenter = const LatLng(33.9716, -6.8498);
  LatLng? _myLocation;

  @override
  void initState() {
    super.initState();
    _refCtrl = TextEditingController(text: widget.parcelle?.reference);
    _superfCtrl = TextEditingController(
      text: widget.parcelle?.superficie?.toStringAsFixed(2) ?? '',
    );
    _plantsCtrl = TextEditingController(
      text: widget.parcelle?.nombrePlants?.toString() ?? '',
    );
    _polygonPoints = widget.parcelle?.polygonPoints ?? [];
    _selectedCultureId = widget.parcelle?.cultureId;
    _selectedVarieteId = widget.parcelle?.varieteId;

    if (_polygonPoints.isNotEmpty) {
      _mapCenter = PolygonUtils.calculateCentroid(_polygonPoints);
    } else {
      _getCurrentLocation();
    }

    if (_selectedCultureId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadVarietes(_selectedCultureId!);
      });
    }
  }

  @override
  void dispose() {
    _refCtrl.dispose(); _superfCtrl.dispose(); _plantsCtrl.dispose();
    super.dispose();
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _locating = true);
    try {
      final perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 10),
      );
      setState(() {
        _mapCenter = LatLng(pos.latitude, pos.longitude);
        _myLocation = _mapCenter;
        _locating = false;
      });
      _mapController.move(_mapCenter, 16);
    } catch (e) {
      setState(() => _locating = false);
    }
  }

  void _onMapTap(TapPosition _, LatLng point) {
    if (!_drawingMode || _isDraggingPoint) return;
    setState(() {
      _polygonPoints.add(point);
      _updateSuperficie();
    });
  }

  void _onPointPanUpdate(DragUpdateDetails details, int index) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final local = box.globalToLocal(details.globalPosition);
    try {
      final latLng = _mapController.camera.pointToLatLng(
        math.Point(local.dx, local.dy),
      );
      setState(() {
        _polygonPoints[index] = latLng;
        _updateSuperficie();
      });
    } catch (_) {}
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

  void _updateSuperficie() {
    if (_polygonPoints.length >= 3) {
      final area = PolygonUtils.calculateArea(_polygonPoints);
      _superfCtrl.text = area.toStringAsFixed(4);
    }
  }

  void _undoLastPoint() {
    if (_polygonPoints.isNotEmpty) {
      setState(() {
        _polygonPoints.removeLast();
        _updateSuperficie();
      });
    }
  }

  void _clearPolygon() {
    setState(() {
      _polygonPoints.clear();
      _superfCtrl.clear();
    });
  }

  Future<void> _loadVarietes(int cultureId) async {
    final varietes = await ref.read(cultureRepositoryProvider).getVarietesByCulture(cultureId);
    setState(() {
      _varietes = varietes;
      if (!varietes.any((v) => v.id == _selectedVarieteId)) {
        _selectedVarieteId = null;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final now = DateTime.now().toIso8601String();
    try {
      final parcelle = ParcelleModel(
        id: widget.parcelle?.id,
        reference: _refCtrl.text.trim(),
        superficie: double.tryParse(_superfCtrl.text),
        cultureId: _selectedCultureId,
        varieteId: _selectedVarieteId,
        nombrePlants: int.tryParse(_plantsCtrl.text),
        coordinates: PolygonUtils.pointsToJson(_polygonPoints),
        createdAt: widget.parcelle?.createdAt ?? now,
        updatedAt: now,
      );
      final repo = ref.read(parcelleRepositoryProvider);
      if (widget.parcelle == null) {
        await repo.insert(parcelle);
      } else {
        await repo.update(parcelle);
      }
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
    final culturesAsync      = ref.watch(culturesListProvider);
    final parcellesAsync     = ref.watch(parcellesListProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.parcelle == null ? 'Nouvelle parcelle' : 'Modifier parcelle'),
        actions: [
          if (_loading)
            const Padding(padding: EdgeInsets.all(16), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)))
          else
            TextButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save, color: Colors.white),
              label: const Text(AppStrings.enregistrer, style: TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: Column(
        children: [
          // Map
          Expanded(
            flex: 3,
            child: Stack(
              children: [
                FlutterMap(
                  key: _mapKey,
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _mapCenter,
                    initialZoom: 16,
                    maxZoom: 21,
                    onTap: _onMapTap,
                    interactionOptions: InteractionOptions(
                      flags: _isDraggingPoint
                          ? InteractiveFlag.none
                          : InteractiveFlag.all,
                    ),
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: _tileType.url,
                      userAgentPackageName: 'com.phytomonitor.app',
                      maxNativeZoom: _tileType.maxNativeZoom,
                      maxZoom: 21,
                      errorTileCallback: (tile, error, stackTrace) {},
                    ),
                    // Parcelles existantes (fond grisé)
                    if (parcellesAsync.value != null)
                      PolygonLayer(
                        polygons: parcellesAsync.value!
                            .where((p) =>
                                p.id != widget.parcelle?.id &&
                                p.polygonPoints.length >= 3)
                            .map((p) => Polygon(
                                  points: p.polygonPoints,
                                  color: Colors.grey.withValues(alpha: 0.25),
                                  isFilled: true,
                                  borderColor: Colors.grey.shade500,
                                  borderStrokeWidth: 1.5,
                                ))
                            .toList(),
                      ),
                    if (_polygonPoints.length >= 3)
                      PolygonLayer(
                        polygons: [
                          Polygon(
                            points: _polygonPoints,
                            color: AppColors.parcelleColor.withValues(alpha: 0.45),
                            isFilled: true,
                            borderColor: AppColors.parcelleColor,
                            borderStrokeWidth: 2.5,
                          ),
                        ],
                      ),
                    PolylineLayer(
                      polylines: [
                        if (_polygonPoints.length >= 2)
                          Polyline(
                            points: _polygonPoints,
                            color: AppColors.parcelleColor,
                            strokeWidth: 2,
                          ),
                      ],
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
                    MarkerLayer(
                      markers: _polygonPoints.asMap().entries.map((e) {
                        final idx = e.key;
                        final isDragging = _draggingPointIndex == idx;
                        return Marker(
                          point: e.value,
                          width: isDragging ? 36 : 26,
                          height: isDragging ? 36 : 26,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanStart: (_) => setState(() {
                              _draggingPointIndex = idx;
                              _isDraggingPoint = true;
                            }),
                            onPanUpdate: (d) => _onPointPanUpdate(d, idx),
                            onPanEnd: (_) => setState(() {
                              _draggingPointIndex = null;
                              _isDraggingPoint = false;
                            }),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 120),
                              decoration: BoxDecoration(
                                color: isDragging
                                    ? Colors.white
                                    : (idx == 0 ? AppColors.accent : AppColors.parcelleColor),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDragging ? AppColors.parcelleColor : Colors.white,
                                  width: isDragging ? 3 : 2,
                                ),
                                boxShadow: isDragging
                                    ? [const BoxShadow(color: Colors.black38, blurRadius: 8)]
                                    : null,
                              ),
                              child: isDragging
                                  ? const Icon(Icons.open_with, size: 16, color: AppColors.parcelleColor)
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
                // Map controls
                Positioned(
                  top: 12,
                  right: 12,
                  child: Column(
                    children: [
                      // Type de carte
                      _buildMapTypeButton(),
                      const SizedBox(height: 8),
                      // Zoom avant
                      _MapButton(
                        icon: Icons.add,
                        tooltip: 'Zoom avant',
                        onTap: () {
                          try {
                            final cam = _mapController.camera;
                            if (cam.zoom < 21) {
                              _mapController.move(cam.center, cam.zoom + 1);
                            }
                          } catch (_) {}
                        },
                      ),
                      const SizedBox(height: 4),
                      // Zoom arrière
                      _MapButton(
                        icon: Icons.remove,
                        tooltip: 'Zoom arrière',
                        onTap: () {
                          try {
                            final cam = _mapController.camera;
                            _mapController.move(cam.center, cam.zoom - 1);
                          } catch (_) {}
                        },
                      ),
                      const SizedBox(height: 8),
                      // Ma position
                      _MapButton(
                        icon: Icons.my_location,
                        tooltip: AppStrings.positionActuelle,
                        onTap: _getCurrentLocation,
                      ),
                      const SizedBox(height: 8),
                      // Dessin
                      _MapButton(
                        icon: _drawingMode ? Icons.edit_off : Icons.edit_location_alt,
                        color: _drawingMode ? AppColors.accent : AppColors.primary,
                        tooltip: _drawingMode ? 'Arrêter le dessin' : AppStrings.dessinerParcelle,
                        onTap: () => setState(() => _drawingMode = !_drawingMode),
                      ),
                      const SizedBox(height: 8),
                      _MapButton(
                        icon: Icons.undo,
                        tooltip: 'Annuler dernier point',
                        onTap: _undoLastPoint,
                      ),
                      const SizedBox(height: 8),
                      _MapButton(
                        icon: Icons.clear,
                        color: AppColors.error,
                        tooltip: 'Effacer polygone',
                        onTap: _clearPolygon,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 12,
                  left: 12,
                  right: 70,
                  child: AnimatedOpacity(
                    opacity: (_drawingMode || _polygonPoints.isNotEmpty) ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: _isDraggingPoint ? AppColors.accent : AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _isDraggingPoint ? Icons.open_with : Icons.touch_app,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _isDraggingPoint
                                  ? 'Déplacez le point...'
                                  : _drawingMode
                                      ? '${_polygonPoints.length} point(s) — tapez pour ajouter, glissez un point pour le déplacer'
                                      : '${_polygonPoints.length} point(s) — glissez un point pour le déplacer',
                              style: const TextStyle(color: Colors.white, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (_locating)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
          // Area info bar
          if (_polygonPoints.length >= 3)
            Container(
              color: AppColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Superficie calculée:', style: TextStyle(color: Colors.white70, fontSize: 12)),
                  Text(
                    '${PolygonUtils.calculateArea(_polygonPoints).toStringAsFixed(4)} ha',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ],
              ),
            ),
          // Form
          Expanded(
            flex: 2,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _refCtrl,
                      decoration: const InputDecoration(
                        labelText: AppStrings.reference,
                        prefixIcon: Icon(Icons.tag),
                      ),
                      validator: (v) => Validators.required(v, 'La référence'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _superfCtrl,
                      decoration: const InputDecoration(
                        labelText: AppStrings.superficie,
                        prefixIcon: Icon(Icons.square_foot),
                        helperText: AppStrings.superficieAuto,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) => Validators.positiveNumber(v, 'La superficie'),
                    ),
                    const SizedBox(height: 12),
                    culturesAsync.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (_, __) => const SizedBox(),
                      data: (cultures) {
                        final safeValue = cultures.any((c) => c.id == _selectedCultureId)
                            ? _selectedCultureId
                            : null;
                        return DropdownButtonFormField<int?>(
                          key: ValueKey('culture_$safeValue'),
                          initialValue: safeValue,
                          decoration: const InputDecoration(
                            labelText: AppStrings.culture,
                            prefixIcon: Icon(Icons.eco_outlined),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(value: null, child: Text('-- Sélectionner --')),
                            ...cultures.map((c) => DropdownMenuItem<int?>(value: c.id, child: Text(c.nom))),
                          ],
                          onChanged: (v) {
                            setState(() {
                              _selectedCultureId = v;
                              _selectedVarieteId = null;
                              _varietes = [];
                            });
                            if (v != null) _loadVarietes(v);
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_selectedCultureId != null)
                      DropdownButtonFormField<int?>(
                        key: ValueKey('variete_${_selectedVarieteId}_${_varietes.length}'),
                        initialValue: _varietes.any((v) => v.id == _selectedVarieteId)
                            ? _selectedVarieteId
                            : null,
                        decoration: const InputDecoration(
                          labelText: AppStrings.variete,
                          prefixIcon: Icon(Icons.grain),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(value: null, child: Text('-- Sélectionner --')),
                          ..._varietes.map((v) => DropdownMenuItem<int?>(value: v.id, child: Text(v.nom))),
                        ],
                        onChanged: (v) => setState(() => _selectedVarieteId = v),
                      ),
                    if (_selectedCultureId != null) const SizedBox(height: 12),
                    TextFormField(
                      controller: _plantsCtrl,
                      decoration: const InputDecoration(
                        labelText: AppStrings.nombrePlants,
                        prefixIcon: Icon(Icons.nature),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (v) => Validators.positiveNumber(v, 'Le nombre de plants'),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _MapButton({
    required this.icon,
    this.color = AppColors.primary,
    required this.tooltip,
    required this.onTap,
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
              child: Icon(icon, color: color, size: 22),
            ),
          ),
        ),
      );
}
