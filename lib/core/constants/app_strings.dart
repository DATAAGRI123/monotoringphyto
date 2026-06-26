class AppStrings {
  // App
  static const String appName = 'PhytoMonitor';
  static const String appNameAr = 'فيتو مونيتور';

  // Navigation
  static const String parcelles = 'Parcelles';
  static const String cultures = 'Cultures';
  static const String ravageurs = 'Ravageurs';
  static const String utilisateurs = 'Utilisateurs';
  static const String surveillance = 'Surveillance';

  static const String parcellesAr = 'القطع';
  static const String culturesAr = 'المزروعات';
  static const String ravageursAr = 'الآفات';
  static const String utilisateursAr = 'المستخدمون';
  static const String surveillanceAr = 'المراقبة';

  // Actions
  static const String ajouter = 'Ajouter';
  static const String modifier = 'Modifier';
  static const String supprimer = 'Supprimer';
  static const String enregistrer = 'Enregistrer';
  static const String annuler = 'Annuler';
  static const String confirmer = 'Confirmer';
  static const String fermer = 'Fermer';
  static const String rechercher = 'Rechercher';

  // Auth
  static const String connexion = 'Connexion';
  static const String deconnexion = 'Déconnexion';
  static const String email = 'Email';
  static const String motDePasse = 'Mot de passe';
  static const String nom = 'Nom';
  static const String telephone = 'Téléphone';
  static const String adresse = 'Adresse';
  static const String role = 'Rôle';
  static const String admin = 'Admin';
  static const String agent = 'Agent';
  static const String superUser = 'Super Admin';

  // Parcelle
  static const String reference = 'Référence';
  static const String superficie = 'Superficie (ha)';
  static const String culture = 'Culture';
  static const String variete = 'Variété';
  static const String nombrePlants = 'Nombre de plants';
  static const String dessinerParcelle = 'Dessiner la parcelle';
  static const String parcelleEnregistree = 'Parcelle enregistrée avec succès';
  static const String supprimerParcelle = 'Supprimer la parcelle';
  static const String confirmSuppression = 'Êtes-vous sûr de vouloir supprimer ?';
  static const String coordonnees = 'Coordonnées GPS';
  static const String superficieAuto = 'Superficie calculée automatiquement';

  // Culture
  static const String nomCulture = 'Nom de la culture';
  static const String varietes = 'Variétés';
  static const String ajouterVariete = 'Ajouter une variété';
  static const String nomVariete = 'Nom de la variété';

  // Ravageur
  static const String nomRavageur = 'Nom du ravageur';
  static const String description = 'Description';
  static const String photo = 'Photo';
  static const String culturesAttaquees = 'Cultures attaquées';
  static const String selectionnerPhoto = 'Sélectionner une photo';
  static const String galerie = 'Galerie';
  static const String camera = 'Caméra';

  // Monitoring
  static const String nouvelleSurveillance = 'Nouvelle surveillance';
  static const String ravageur = 'Ravageur';
  static const String intensite = 'Intensité';
  static const String voie = 'Voie';
  static const String images = 'Images';
  static const String ajouterImages = 'Ajouter des images';
  static const String parcelleDetectee = 'Parcelle détectée automatiquement';
  static const String aucuneParcelle = 'Aucune parcelle trouvée à cet emplacement';
  static const String positionActuelle = 'Position actuelle';

  // Errors
  static const String erreurChamp = 'Ce champ est requis';
  static const String erreurEmail = 'Email invalide';
  static const String erreurMotDePasse = 'Mot de passe trop court (min. 6 caractères)';
  static const String erreurConnexion = 'Email ou mot de passe incorrect';
  static const String erreurGPS = 'Impossible d\'obtenir la position GPS';
  static const String erreurPermission = 'Permission refusée';

  // Intensity labels
  static const List<String> intensiteLabels = [
    '0 - Aucun',
    '1 - Très faible',
    '2 - Faible',
    '3 - Moyen',
    '4 - Fort',
    '5 - Très fort',
  ];

  static const List<String> intensiteLabelsAr = [
    '0 - معدوم',
    '1 - ضعيف جداً',
    '2 - ضعيف',
    '3 - متوسط',
    '4 - قوي',
    '5 - قوي جداً',
  ];
}
