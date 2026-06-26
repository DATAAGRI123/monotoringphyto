import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../database/database_helper.dart';
import 'connectivity_service.dart';
import 'firebase_service.dart';
import 'storage_service.dart';

/// Synchronise automatiquement les données locales (Sembast) vers Firebase
/// dès que la connexion réseau est détectée.
///
/// Chaque enregistrement local possède deux champs de contrôle :
///   - `synced`      : bool  — false si non encore envoyé à Firebase
///   - `firebase_id` : String? — ID Firestore une fois synchronisé
///   - `deleted`     : bool  — true si supprimé localement mais pas encore sur Firebase
class SyncService {
  static final SyncService instance = SyncService._internal();
  SyncService._internal();

  bool _isSyncing = false;

  /// Démarre l'écoute du réseau et lance une sync initiale si connecté.
  void start() {
    _runMigrations().then((_) {
      if (ConnectivityService.instance.isConnected) {
        _syncAll();
      }
    });

    // Déclenche une sync dès qu'une session Firebase anonyme est établie.
    // Résout la race condition : si _syncAll() a été tenté avant que
    // signInAnonymously() ait terminé, cette écoute relance la sync une fois
    // l'auth disponible.
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && ConnectivityService.instance.isConnected) {
        debugPrint('[SyncService] Auth Firebase établie (${user.uid}) → sync...');
        _syncAll();
      }
    });

    ConnectivityService.instance.onConnectivityChanged.listen((connected) {
      if (connected) {
        debugPrint('[SyncService] Connexion détectée → synchronisation...');
        _syncAll();
      } else {
        debugPrint('[SyncService] Connexion perdue → mode hors-ligne.');
      }
    });
  }

  /// Exécute toutes les migrations dans l'ordre.
  Future<void> _runMigrations() async {
    await _migratePasswordHashes();
    await _migrateForceResync();
  }

  /// Migration v2 : force le re-upload de tous les users locaux avec password_hash.
  Future<void> _migratePasswordHashes() async {
    const key = 'migration_password_hash_v2';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(key) == true) return;

    final db = await DatabaseHelper.instance.database;
    final withHash = await usersStore.find(
      db,
      finder: Finder(
        filter: Filter.and([
          Filter.notEquals('password_hash', null),
          Filter.notEquals('password_hash', ''),
          Filter.notEquals('role', 'superuser'),
        ]),
      ),
    );
    for (final u in withHash) {
      await usersStore.record(u.key).update(db, {'synced': false});
    }
    await prefs.setBool(key, true);
    debugPrint('[SyncService] Migration v2 : ${withHash.length} user(s) marqués pour re-sync.');
  }

  /// Migration v3 : force la re-synchronisation de tous les comptes utilisateurs
  /// vers Firebase. Nécessaire après l'activation des règles Firestore sécurisées
  /// (request.auth != null) qui bloquaient silencieusement les uploads précédents.
  Future<void> _migrateForceResync() async {
    const key = 'migration_force_resync_v3';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(key) == true) return;

    final db = await DatabaseHelper.instance.database;
    final users = await usersStore.find(
      db,
      finder: Finder(
        filter: Filter.and([
          Filter.notEquals('role', 'superuser'),
          Filter.notEquals('deleted', true),
        ]),
      ),
    );
    for (final u in users) {
      await usersStore.record(u.key).update(db, {'synced': false});
    }
    await prefs.setBool(key, true);
    debugPrint('[SyncService] Migration v3 : ${users.length} user(s) forcés pour re-sync Firebase.');
  }

  /// Synchronise toutes les collections (montante + descendante).
  Future<void> _syncAll() async {
    if (_isSyncing) return;
    _isSyncing = true;
    try {
      // ── Upload : local → Firebase ──────────────────────────────────────────
      await Future.wait([
        _syncStore(store: usersStore,        collection: FirebaseService.kUsers),
        _syncStore(store: culturesStore,     collection: FirebaseService.kCultures),
        _syncStore(store: varietesStore,     collection: FirebaseService.kVarietes),
        _syncStore(store: ravageursStore,    collection: FirebaseService.kRavageurs),
        _syncStore(store: parcellesStore,    collection: FirebaseService.kParcelles),
        _syncStore(store: surveillancesStore,collection: FirebaseService.kSurveillances),
      ]);

      // ── Download : Firebase → local ────────────────────────────────────────
      await Future.wait([
        _pullFromFirebase(store: culturesStore,     collection: FirebaseService.kCultures),
        _pullFromFirebase(store: varietesStore,     collection: FirebaseService.kVarietes),
        _pullFromFirebase(store: ravageursStore,    collection: FirebaseService.kRavageurs),
        _pullFromFirebase(store: parcellesStore,    collection: FirebaseService.kParcelles),
        _pullFromFirebase(store: surveillancesStore,collection: FirebaseService.kSurveillances),
        _pullFromFirebase(store: usersStore,        collection: FirebaseService.kUsers),
      ]);

      debugPrint('[SyncService] Synchronisation terminée.');
    } catch (e) {
      debugPrint('[SyncService] Erreur de synchronisation: $e');
    } finally {
      _isSyncing = false;
    }
  }

  /// Télécharge depuis Firebase les enregistrements absents ou plus récents en local.
  Future<void> _pullFromFirebase({
    required StoreRef<int, Map<String, Object?>> store,
    required String collection,
  }) async {
    final db = await DatabaseHelper.instance.database;
    final fb = FirebaseService.instance;

    final remoteRecords = await fb.getAll(collection);

    for (final remote in remoteRecords) {
      final firebaseId = remote['firebase_id'] as String?;
      if (firebaseId == null) continue;

      // Le superuser ne doit jamais être importé depuis Firebase
      if (store == usersStore && remote['role'] == 'superuser') continue;

      // Cherche l'enregistrement local correspondant
      final locals = await store.find(
        db,
        finder: Finder(filter: Filter.equals('firebase_id', firebaseId)),
      );

      // Convertir les Timestamp Firestore en String ISO pour Sembast
      final localData = remote.map((k, v) =>
          MapEntry(k, v is Timestamp ? v.toDate().toIso8601String() : v));
      localData.remove('firebase_id');
      localData['firebase_id'] = firebaseId;
      localData['synced'] = true;
      localData['deleted'] = false;

      if (locals.isEmpty) {
        await store.add(db, localData);
      } else {
        final local = locals.first;

        // Cas prioritaire : restaurer password_hash si local est vide et Firebase l'a
        final localHash = local.value['password_hash'];
        final remoteHash = localData['password_hash'];
        if ((localHash == null || localHash == '') &&
            remoteHash != null && remoteHash != '') {
          await store.record(local.key).update(db, {'password_hash': remoteHash});
        }

        // Mise à jour générale si pas de modification locale en attente
        if (local.value['synced'] == true) {
          final localUpdated = local.value['updated_at'] as String?;
          final remoteUpdated = remote['updated_at'] as String?;
          if (remoteUpdated != null &&
              (localUpdated == null ||
                  remoteUpdated.compareTo(localUpdated) >= 0)) {
            // Conserver le password_hash local s'il existe déjà
            if ((local.value['password_hash'] != null &&
                    local.value['password_hash'] != '') &&
                (localData['password_hash'] == null ||
                    localData['password_hash'] == '')) {
              localData['password_hash'] = local.value['password_hash'];
            }
            await store.record(local.key).update(db, localData);
          }
        }
      }
    }
  }

  /// Synchronise un [store] Sembast vers une [collection] Firestore.
  /// Gère : insert, update et delete différés.
  /// [excludeFields] : champs à ne pas envoyer à Firebase (ex: password_hash).
  Future<void> _syncStore({
    required StoreRef<int, Map<String, Object?>> store,
    required String collection,
    List<String> excludeFields = const [],
  }) async {
    final db = await DatabaseHelper.instance.database;
    final fb = FirebaseService.instance;

    // 1️⃣  Suppressions en attente (deleted=true)
    final toDelete = await store.find(
      db,
      finder: Finder(filter: Filter.equals('deleted', true)),
    );
    for (final record in toDelete) {
      final firebaseId = record.value['firebase_id'] as String?;
      if (firebaseId != null) {
        await fb.deleteDocument(collection, firebaseId);
      }
      await store.record(record.key).delete(db);
    }

    // 2️⃣  Insertions / mises à jour en attente (synced=false, deleted≠true)
    final pending = await store.find(
      db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('synced', false),
          Filter.notEquals('deleted', true),
        ]),
      ),
    );

    for (final record in pending) {
      // Le superuser reste local uniquement : jamais envoyé à Firebase
      if (store == usersStore && record.value['role'] == 'superuser') {
        await store.record(record.key).update(db, {'synced': true});
        continue;
      }

      final data = Map<String, dynamic>.from(record.value);
      final firebaseId = data.remove('firebase_id') as String?;
      data.remove('synced');
      data.remove('deleted');
      for (final field in excludeFields) {
        data.remove(field);
      }
      data['local_id'] = record.key;

      // ── Upload photos avant envoi Firestore ─────────────────────────────
      if (store == usersStore) {
        // Ne jamais envoyer le chemin local de la photo.
        // password_hash (déjà haché en SHA-256) est envoyé pour permettre
        // la connexion et la création de compte depuis une autre machine.
        data.remove('photo_path');
        // Upload si photo locale présente sans URL
        final localPath = record.value['photo_path'] as String?;
        final existingUrl = record.value['photo_url'] as String?;
        if (localPath != null && localPath.isNotEmpty && existingUrl == null) {
          final url = await StorageService.instance.uploadFile(
            localPath,
            StorageService.userPhotoPath(record.key),
          );
          if (url != null) {
            await store.record(record.key).update(db, {'photo_url': url});
            data['photo_url'] = url;
          }
        }
      }

      if (store == ravageursStore) {
        data.remove('photo_path');
        final localPath = record.value['photo_path'] as String?;
        final existingUrl = record.value['photo_url'] as String?;
        if (localPath != null && localPath.isNotEmpty && existingUrl == null) {
          final url = await StorageService.instance.uploadFile(
            localPath,
            StorageService.ravageurPhotoPath(record.key),
          );
          if (url != null) {
            await store.record(record.key).update(db, {'photo_url': url});
            data['photo_url'] = url;
          }
        }
      }

      if (store == surveillancesStore) {
        // Récupère les images locales, upload celles sans URL, inclut les URLs
        final images = await surveillanceImagesStore.find(
          db,
          finder: Finder(filter: Filter.equals('surveillance_id', record.key)),
        );
        final urls = <String>[];
        for (var i = 0; i < images.length; i++) {
          final img = images[i];
          final existingUrl = img.value['image_url'] as String?;
          if (existingUrl != null && existingUrl.isNotEmpty) {
            urls.add(existingUrl);
          } else {
            final localPath = img.value['image_path'] as String?;
            if (localPath != null && localPath.isNotEmpty) {
              final url = await StorageService.instance.uploadFile(
                localPath,
                StorageService.surveillanceImagePath(record.key, i),
              );
              if (url != null) {
                await surveillanceImagesStore
                    .record(img.key)
                    .update(db, {'image_url': url});
                urls.add(url);
              }
            }
          }
        }
        data['image_urls'] = urls;
      }
      // ────────────────────────────────────────────────────────────────────

      try {
        if (firebaseId == null) {
          // Vérifier l'unicité de l'email avant d'insérer dans Firebase
          String? resolvedId;
          if (store == usersStore) {
            final email = record.value['email'] as String? ?? '';
            resolvedId = await fb.findUserByEmail(email);
          }

          if (resolvedId != null) {
            // Email déjà présent dans Firebase → lier sans créer de doublon
            await fb.updateDocument(collection, resolvedId, data);
            await store.record(record.key).update(db, {
              'synced': true,
              'firebase_id': resolvedId,
            });
            debugPrint('[SyncService] Email existant lié: ${record.value['email']} → $resolvedId');
          } else {
            final newId = await fb.addDocument(collection, data);
            await store.record(record.key).update(db, {
              'synced': true,
              'firebase_id': newId,
            });
          }
        } else {
          await fb.updateDocument(collection, firebaseId, data);
          await store.record(record.key).update(db, {'synced': true});
        }
      } catch (e) {
        debugPrint('[SyncService] Échec sync record ${record.key}: $e');
      }
    }
  }

  /// Force une synchronisation manuelle (ex: bouton rafraîchir).
  Future<void> forceSync() async {
    if (!ConnectivityService.instance.isConnected) {
      debugPrint('[SyncService] Pas de connexion — sync impossible.');
      return;
    }
    await _syncAll();
  }

  /// Retourne le nombre total d'enregistrements non synchronisés.
  Future<int> pendingCount() async {
    final db = await DatabaseHelper.instance.database;
    int count = 0;
    for (final store in [usersStore, culturesStore, varietesStore, ravageursStore, parcellesStore, surveillancesStore]) {
      count += await store.count(
        db,
        filter: Filter.equals('synced', false),
      );
    }
    return count;
  }
}
