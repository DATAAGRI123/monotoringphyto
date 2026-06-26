import 'package:latlong2/latlong.dart';
import '../../../../core/utils/polygon_utils.dart';

class ParcelleModel {
  final int? id;
  final String reference;
  final double? superficie;
  final int? cultureId;
  final int? varieteId;
  final int? nombrePlants;
  final String coordinates; // semicolon-separated "lat,lng" pairs
  final String? createdAt;
  final String? updatedAt;

  // Joined fields (not stored in DB)
  final String? cultureNom;
  final String? varieteNom;
  final int? varieteColorValue; // couleur ARGB de la variété

  const ParcelleModel({
    this.id,
    required this.reference,
    this.superficie,
    this.cultureId,
    this.varieteId,
    this.nombrePlants,
    this.coordinates = '',
    this.createdAt,
    this.updatedAt,
    this.cultureNom,
    this.varieteNom,
    this.varieteColorValue,
  });

  factory ParcelleModel.fromMap(Map<String, dynamic> map) => ParcelleModel(
        id: map['id'] as int?,
        reference: map['reference'] as String,
        superficie: (map['superficie'] as num?)?.toDouble(),
        cultureId: map['culture_id'] as int?,
        varieteId: map['variete_id'] as int?,
        nombrePlants: map['nombre_plants'] as int?,
        coordinates: map['coordinates'] as String? ?? '',
        createdAt: map['created_at'] as String?,
        updatedAt: map['updated_at'] as String?,
        cultureNom: map['culture_nom'] as String?,
        varieteNom: map['variete_nom'] as String?,
        varieteColorValue: (map['variete_color_value'] as num?)?.toInt(),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'reference': reference,
        'superficie': superficie,
        'culture_id': cultureId,
        'variete_id': varieteId,
        'nombre_plants': nombrePlants,
        'coordinates': coordinates,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  List<LatLng> get polygonPoints => PolygonUtils.jsonToPoints(coordinates);

  int get displayColorValue => varieteColorValue ?? 0xFF4CAF50; // vert par défaut

  ParcelleModel copyWith({
    int? id,
    String? reference,
    double? superficie,
    int? cultureId,
    int? varieteId,
    int? nombrePlants,
    String? coordinates,
    String? createdAt,
    String? updatedAt,
    String? cultureNom,
    String? varieteNom,
    int? varieteColorValue,
  }) =>
      ParcelleModel(
        id: id ?? this.id,
        reference: reference ?? this.reference,
        superficie: superficie ?? this.superficie,
        cultureId: cultureId ?? this.cultureId,
        varieteId: varieteId ?? this.varieteId,
        nombrePlants: nombrePlants ?? this.nombrePlants,
        coordinates: coordinates ?? this.coordinates,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        cultureNom: cultureNom ?? this.cultureNom,
        varieteNom: varieteNom ?? this.varieteNom,
        varieteColorValue: varieteColorValue ?? this.varieteColorValue,
      );
}
