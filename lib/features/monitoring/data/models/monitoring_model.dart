class SurveillanceModel {
  final int? id;
  final int? parcelleId;
  final int? ravageurId;
  final int? userId;
  final int intensite;
  final String? voie;
  final double? coordonneesX;
  final double? coordonneesY;
  final String? dateSurveillance;
  final String? createdAt;
  final List<String> imagePaths;
  final List<String> imageUrls;

  // Joined fields
  final String? parcelleRef;
  final int? cultureId;
  final String? cultureNom;
  final String? ravageurNom;
  final String? ravageurPhotoPath;
  final String? userNom;

  const SurveillanceModel({
    this.id,
    this.parcelleId,
    this.ravageurId,
    this.userId,
    this.intensite = 0,
    this.voie,
    this.coordonneesX,
    this.coordonneesY,
    this.dateSurveillance,
    this.createdAt,
    this.imagePaths = const [],
    this.imageUrls = const [],
    this.parcelleRef,
    this.cultureId,
    this.cultureNom,
    this.ravageurNom,
    this.ravageurPhotoPath,
    this.userNom,
  });

  factory SurveillanceModel.fromMap(
    Map<String, dynamic> map, {
    List<String>? imagePaths,
    List<String>? imageUrls,
  }) =>
      SurveillanceModel(
        id: map['id'] as int?,
        parcelleId: map['parcelle_id'] as int?,
        ravageurId: map['ravageur_id'] as int?,
        userId: map['user_id'] as int?,
        intensite: map['intensite'] as int? ?? 0,
        voie: map['voie'] as String?,
        coordonneesX: (map['coordonnees_x'] as num?)?.toDouble(),
        coordonneesY: (map['coordonnees_y'] as num?)?.toDouble(),
        dateSurveillance: map['date_surveillance'] as String?,
        createdAt: map['created_at'] as String?,
        imagePaths: imagePaths ?? [],
        imageUrls: imageUrls ?? [],
        parcelleRef: map['parcelle_ref'] as String?,
        cultureId: map['culture_id'] as int?,
        cultureNom: map['culture_nom'] as String?,
        ravageurNom: map['ravageur_nom'] as String?,
        ravageurPhotoPath: map['ravageur_photo_path'] as String?,
        userNom: map['user_nom'] as String?,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'parcelle_id': parcelleId,
        'ravageur_id': ravageurId,
        'user_id': userId,
        'intensite': intensite,
        'voie': voie,
        'coordonnees_x': coordonneesX,
        'coordonnees_y': coordonneesY,
        'date_surveillance': dateSurveillance,
        'created_at': createdAt,
      };

  SurveillanceModel copyWith({
    int? id,
    int? parcelleId,
    int? ravageurId,
    int? userId,
    int? intensite,
    String? voie,
    double? coordonneesX,
    double? coordonneesY,
    String? dateSurveillance,
    String? createdAt,
    List<String>? imagePaths,
    List<String>? imageUrls,
    String? parcelleRef,
    int? cultureId,
    String? cultureNom,
    String? ravageurNom,
    String? ravageurPhotoPath,
    String? userNom,
  }) =>
      SurveillanceModel(
        id: id ?? this.id,
        parcelleId: parcelleId ?? this.parcelleId,
        ravageurId: ravageurId ?? this.ravageurId,
        userId: userId ?? this.userId,
        intensite: intensite ?? this.intensite,
        voie: voie ?? this.voie,
        coordonneesX: coordonneesX ?? this.coordonneesX,
        coordonneesY: coordonneesY ?? this.coordonneesY,
        dateSurveillance: dateSurveillance ?? this.dateSurveillance,
        createdAt: createdAt ?? this.createdAt,
        imagePaths: imagePaths ?? this.imagePaths,
        imageUrls: imageUrls ?? this.imageUrls,
        parcelleRef: parcelleRef ?? this.parcelleRef,
        cultureId: cultureId ?? this.cultureId,
        cultureNom: cultureNom ?? this.cultureNom,
        ravageurNom: ravageurNom ?? this.ravageurNom,
        ravageurPhotoPath: ravageurPhotoPath ?? this.ravageurPhotoPath,
        userNom: userNom ?? this.userNom,
      );
}
