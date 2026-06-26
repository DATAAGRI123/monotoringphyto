import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Service d'accès à Firebase Firestore.
/// Fournit des méthodes CRUD génériques pour chaque collection.
class FirebaseService {
  static final FirebaseService instance = FirebaseService._internal();
  FirebaseService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ── Collections Firestore ────────────────────────────────────────────────
  static const String kParcelles        = 'parcelles';
  static const String kSurveillances   = 'surveillances';
  static const String kUsers           = 'users';
  static const String kCultures        = 'cultures';
  static const String kVarietes        = 'varietes';
  static const String kRavageurs       = 'ravageurs';
  static const String kCultureRavageur = 'culture_ravageur';

  // ── Authentification anonyme ─────────────────────────────────────────────

  /// Garantit qu'un utilisateur anonyme Firebase est connecté avant toute
  /// opération Firestore. Appelé automatiquement par chaque méthode publique.
  /// Si l'authentification anonyme n'est pas activée dans la console Firebase,
  /// activer : Console → Authentication → Sign-in method → Anonyme → Activer.
  Future<void> _ensureAuth() async {
    if (_auth.currentUser != null) return;
    try {
      await _auth.signInAnonymously();
      debugPrint('[FirebaseService] Connexion anonyme établie.');
    } catch (e) {
      debugPrint(
        '[FirebaseService] Échec connexion anonyme: $e\n'
        '→ Activer "Anonyme" dans Firebase Console > Authentication > Sign-in method.',
      );
      rethrow;
    }
  }

  // ── Méthodes génériques ──────────────────────────────────────────────────

  /// Ajoute un document dans [collection] et retourne son ID Firestore.
  Future<String> addDocument(
      String collection, Map<String, dynamic> data) async {
    await _ensureAuth();
    final ref = await _firestore.collection(collection).add({
      ...data,
      'synced_at': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Met à jour un document existant [docId] dans [collection].
  Future<void> updateDocument(
      String collection, String docId, Map<String, dynamic> data) async {
    await _ensureAuth();
    await _firestore.collection(collection).doc(docId).set({
      ...data,
      'synced_at': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Supprime un document [docId] dans [collection].
  Future<void> deleteDocument(String collection, String docId) async {
    await _ensureAuth();
    await _firestore.collection(collection).doc(docId).delete();
  }

  /// Récupère tous les documents d'une [collection].
  Future<List<Map<String, dynamic>>> getAll(String collection) async {
    await _ensureAuth();
    final snapshot = await _firestore.collection(collection).get();
    return snapshot.docs
        .map((doc) => {'firebase_id': doc.id, ...doc.data()})
        .toList();
  }

  /// Récupère un document par son ID Firestore.
  Future<Map<String, dynamic>?> getById(
      String collection, String docId) async {
    await _ensureAuth();
    final doc = await _firestore.collection(collection).doc(docId).get();
    if (!doc.exists) return null;
    return {'firebase_id': doc.id, ...doc.data()!};
  }

  /// Cherche un utilisateur par email dans Firestore.
  /// Retourne l'ID Firestore s'il existe, null sinon.
  Future<String?> findUserByEmail(String email) async {
    await _ensureAuth();
    final snapshot = await _firestore
        .collection(kUsers)
        .where('email', isEqualTo: email.trim().toLowerCase())
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) return null;
    return snapshot.docs.first.id;
  }
}
