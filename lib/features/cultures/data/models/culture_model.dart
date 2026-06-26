class VarieteModel {
  final int? id;
  final String nom;
  final int cultureId;
  final String? createdAt;
  final int? colorValue; // couleur ARGB stockée comme int

  const VarieteModel({
    this.id,
    required this.nom,
    required this.cultureId,
    this.createdAt,
    this.colorValue,
  });

  factory VarieteModel.fromMap(Map<String, dynamic> map) => VarieteModel(
        id: map['id'] as int?,
        nom: map['nom'] as String,
        cultureId: map['culture_id'] as int,
        createdAt: map['created_at'] as String?,
        colorValue: (map['color_value'] as num?)?.toInt(),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'nom': nom,
        'culture_id': cultureId,
        'created_at': createdAt,
        if (colorValue != null) 'color_value': colorValue,
      };

  VarieteModel copyWith({
    int? id,
    String? nom,
    int? cultureId,
    String? createdAt,
    int? colorValue,
    bool clearColor = false,
  }) =>
      VarieteModel(
        id: id ?? this.id,
        nom: nom ?? this.nom,
        cultureId: cultureId ?? this.cultureId,
        createdAt: createdAt ?? this.createdAt,
        colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      );
}

class CultureModel {
  final int? id;
  final String nom;
  final String? createdAt;
  final String? updatedAt;
  final List<VarieteModel> varietes;

  const CultureModel({
    this.id,
    required this.nom,
    this.createdAt,
    this.updatedAt,
    this.varietes = const [],
  });

  factory CultureModel.fromMap(Map<String, dynamic> map, {List<VarieteModel>? varietes}) => CultureModel(
        id: map['id'] as int?,
        nom: map['nom'] as String,
        createdAt: map['created_at'] as String?,
        updatedAt: map['updated_at'] as String?,
        varietes: varietes ?? [],
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'nom': nom,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  CultureModel copyWith({
    int? id,
    String? nom,
    String? createdAt,
    String? updatedAt,
    List<VarieteModel>? varietes,
  }) =>
      CultureModel(
        id: id ?? this.id,
        nom: nom ?? this.nom,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        varietes: varietes ?? this.varietes,
      );
}
