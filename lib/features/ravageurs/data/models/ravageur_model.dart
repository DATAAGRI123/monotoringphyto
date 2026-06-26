class RavageurModel {
  final int? id;
  final String nom;
  final String? description;
  final String? photoPath; // chemin local
  final String? photoUrl;  // URL Firebase Storage
  final String? createdAt;
  final String? updatedAt;
  final List<int> cultureIds;

  const RavageurModel({
    this.id,
    required this.nom,
    this.description,
    this.photoPath,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
    this.cultureIds = const [],
  });

  factory RavageurModel.fromMap(Map<String, dynamic> map, {List<int>? cultureIds}) => RavageurModel(
        id: map['id'] as int?,
        nom: map['nom'] as String,
        description: map['description'] as String?,
        photoPath: map['photo_path'] as String?,
        photoUrl: map['photo_url'] as String?,
        createdAt: map['created_at'] as String?,
        updatedAt: map['updated_at'] as String?,
        cultureIds: cultureIds ?? [],
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'nom': nom,
        'description': description,
        'photo_path': photoPath,
        'photo_url': photoUrl,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  RavageurModel copyWith({
    int? id,
    String? nom,
    String? description,
    String? photoPath,
    String? photoUrl,
    String? createdAt,
    String? updatedAt,
    List<int>? cultureIds,
  }) =>
      RavageurModel(
        id: id ?? this.id,
        nom: nom ?? this.nom,
        description: description ?? this.description,
        photoPath: photoPath ?? this.photoPath,
        photoUrl: photoUrl ?? this.photoUrl,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        cultureIds: cultureIds ?? this.cultureIds,
      );
}
