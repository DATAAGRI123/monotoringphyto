class UserModel {
  final int? id;
  final String nom;
  final String email;
  final String passwordHash;
  final String? telephone;
  final String? adresse;
  final String role;
  final String? photoPath; // chemin local
  final String? photoUrl;  // URL Firebase Storage
  final String? createdAt;
  final String? updatedAt;

  const UserModel({
    this.id,
    required this.nom,
    required this.email,
    required this.passwordHash,
    this.telephone,
    this.adresse,
    this.role = 'agent',
    this.photoPath,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
        id: map['id'] as int?,
        nom: map['nom'] as String,
        email: map['email'] as String,
        passwordHash: (map['password_hash'] as String?) ?? '',
        telephone: map['telephone'] as String?,
        adresse: map['adresse'] as String?,
        role: map['role'] as String? ?? 'agent',
        photoPath: map['photo_path'] as String?,
        photoUrl: map['photo_url'] as String?,
        createdAt: map['created_at'] as String?,
        updatedAt: map['updated_at'] as String?,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'nom': nom,
        'email': email,
        'password_hash': passwordHash,
        'telephone': telephone,
        'adresse': adresse,
        'role': role,
        'photo_path': photoPath,
        'photo_url': photoUrl,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  UserModel copyWith({
    int? id,
    String? nom,
    String? email,
    String? passwordHash,
    String? telephone,
    String? adresse,
    String? role,
    String? photoPath,
    String? photoUrl,
    bool clearPhoto = false,
    String? createdAt,
    String? updatedAt,
  }) =>
      UserModel(
        id: id ?? this.id,
        nom: nom ?? this.nom,
        email: email ?? this.email,
        passwordHash: passwordHash ?? this.passwordHash,
        telephone: telephone ?? this.telephone,
        adresse: adresse ?? this.adresse,
        role: role ?? this.role,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        photoUrl: clearPhoto ? null : (photoUrl ?? this.photoUrl),
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  bool get isSuperUser => role == 'superuser';
  bool get isAdmin => role == 'admin' || isSuperUser;
}
