import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Service d'accès à Firebase Storage.
/// Gère l'upload et la suppression des fichiers (photos).
class StorageService {
  static final StorageService instance = StorageService._();
  StorageService._();

  final FirebaseStorage _storage = FirebaseStorage.instance;

  // ── Chemins de stockage Firebase ────────────────────────────────────────────
  static String userPhotoPath(int userId) => 'users/$userId/profile.jpg';
  static String ravageurPhotoPath(int ravageurId) =>
      'ravageurs/$ravageurId/photo.jpg';
  static String surveillanceImagePath(int surveillanceId, int imageIndex) =>
      'surveillances/$surveillanceId/$imageIndex.jpg';

  // ── Persistance locale ──────────────────────────────────────────────────────

  /// Copie un fichier temporaire (cache image_picker) vers le répertoire
  /// permanent de l'application. Retourne le nouveau chemin stable, ou null.
  /// À appeler IMMÉDIATEMENT après pickImage/pickMultiImage.
  static Future<String?> persistImage(String tempPath,
      {String subfolder = 'photos'}) async {
    try {
      final src = File(tempPath);
      if (!src.existsSync()) {
        debugPrint('[Storage] persistImage: fichier source introuvable "$tempPath"');
        return null;
      }
      final appDir = await getApplicationDocumentsDirectory();
      final destDir = Directory('${appDir.path}/$subfolder');
      await destDir.create(recursive: true);
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final ext = tempPath.contains('.') ? tempPath.split('.').last : 'jpg';
      final destPath = '${destDir.path}/$stamp.$ext';
      await src.copy(destPath);
      debugPrint('[Storage] Image copiée vers: $destPath');
      return destPath;
    } catch (e) {
      debugPrint('[Storage] Erreur persistImage: $e');
      return null;
    }
  }

  // ── Upload ──────────────────────────────────────────────────────────────────

  /// Upload un fichier local vers Firebase Storage.
  /// Retourne l'URL de téléchargement, ou null si échec.
  Future<String?> uploadFile(String localPath, String storagePath) async {
    try {
      final file = File(localPath);
      if (!file.existsSync()) {
        debugPrint('[Storage] uploadFile: fichier introuvable "$localPath"');
        return null;
      }
      debugPrint('[Storage] Upload démarré: "$localPath" → "$storagePath"');
      final ref = _storage.ref().child(storagePath);
      final snapshot = await ref.putFile(
        file,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final url = await snapshot.ref.getDownloadURL();
      debugPrint('[Storage] Upload réussi: $url');
      return url;
    } catch (e) {
      debugPrint('[Storage] Erreur upload "$storagePath": $e');
      return null;
    }
  }

  // ── Delete ──────────────────────────────────────────────────────────────────

  /// Supprime un fichier dans Firebase Storage à partir de son URL.
  Future<void> deleteByUrl(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      debugPrint('[Storage] Erreur delete "$url": $e');
    }
  }

  /// Supprime un fichier dans Firebase Storage à partir de son chemin.
  Future<void> deleteByPath(String storagePath) async {
    try {
      await _storage.ref().child(storagePath).delete();
    } catch (e) {
      debugPrint('[Storage] Erreur delete path "$storagePath": $e');
    }
  }
}
