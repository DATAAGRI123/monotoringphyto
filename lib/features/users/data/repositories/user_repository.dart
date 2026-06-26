import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:sembast/sembast.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/storage_service.dart';
import '../models/user_model.dart';

class UserRepository {
  Future<Database> get _db async => DatabaseHelper.instance.database;

  String _hash(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  UserModel _fromRecord(RecordSnapshot<int, Map<String, Object?>> r) =>
      UserModel.fromMap({...r.value, 'id': r.key});

  Map<String, dynamic> _toFirebase(Map<String, dynamic> data, int localId) {
    final fb = Map<String, dynamic>.from(data);
    fb.remove('firebase_id');
    fb.remove('synced');
    fb.remove('deleted');
    fb.remove('photo_path'); // chemin local inutile sur Firebase
    // password_hash est envoyé (déjà haché) pour permettre la connexion
    // et la création de compte depuis une autre machine.
    fb['local_id'] = localId;
    return fb;
  }

  Future<List<UserModel>> getAll() async {
    final db = await _db;
    final records = await usersStore.find(db,
        finder: Finder(
          filter: Filter.notEquals('deleted', true),
          sortOrders: [SortOrder('nom')],
        ));
    return records.map(_fromRecord).toList();
  }

  Future<UserModel?> getById(int id) async {
    final db = await _db;
    final value = await usersStore.record(id).get(db);
    if (value == null) return null;
    return UserModel.fromMap({...value, 'id': id});
  }

  Future<UserModel?> login(String email, String password) async {
    final db = await _db;
    final hash = _hash(password);
    final record = await usersStore.findFirst(db,
        finder: Finder(
            filter: Filter.and([
          Filter.equals('email', email.trim().toLowerCase()),
          Filter.equals('password_hash', hash),
          Filter.notEquals('deleted', true),
        ])));
    if (record == null) return null;
    return _fromRecord(record);
  }

  Future<int> insert(UserModel user) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();

    final localData = {
      'nom': user.nom,
      'email': user.email.trim().toLowerCase(),
      'password_hash': _hash(user.passwordHash),
      'telephone': user.telephone,
      'adresse': user.adresse,
      'role': user.role,
      'photo_path': user.photoPath,
      'photo_url': user.photoUrl,
      'created_at': now,
      'updated_at': now,
      'synced': false,
      'firebase_id': null,
      'deleted': false,
    };

    final id = await usersStore.add(db, localData);

    // Upload photo avec l'id local définitif
    if (user.photoPath != null && ConnectivityService.instance.isConnected) {
      final url = await StorageService.instance.uploadFile(
        user.photoPath!,
        StorageService.userPhotoPath(id),
      );
      if (url != null) {
        await usersStore.record(id).update(db, {'photo_url': url});
        localData['photo_url'] = url;
      }
    }

    if (ConnectivityService.instance.isConnected) {
      try {
        final fb = FirebaseService.instance;
        // Vérifie qu'aucun document Firebase n'existe déjà pour cet email,
        // afin d'éviter les doublons (ex: compte déjà créé depuis une autre machine).
        final existingId = await fb.findUserByEmail(localData['email'] as String);
        final firebaseId = existingId != null
            ? (await fb.updateDocument(
                    FirebaseService.kUsers, existingId, _toFirebase(localData, id))
                .then((_) => existingId))
            : await fb.addDocument(FirebaseService.kUsers, _toFirebase(localData, id));
        await usersStore.record(id).update(db, {
          'synced': true,
          'firebase_id': firebaseId,
        });
      } catch (e) {
        debugPrint('[UserRepository] Échec sync Firebase à la création (id=$id): $e');
      }
    }

    return id;
  }

  Future<void> update(UserModel user, {String? newPassword}) async {
    if (user.id == null) throw ArgumentError('Impossible de mettre à jour un utilisateur sans id');
    final db = await _db;
    final now = DateTime.now().toIso8601String();

    // Upload photo si une photo locale est présente sans URL Firebase
    String? photoUrl = user.photoUrl;
    if (user.photoPath != null &&
        user.photoUrl == null &&
        ConnectivityService.instance.isConnected) {
      photoUrl = await StorageService.instance.uploadFile(
        user.photoPath!,
        StorageService.userPhotoPath(user.id!),
      );
    }

    final updateData = {
      'nom': user.nom,
      'email': user.email.trim().toLowerCase(),
      'password_hash': newPassword != null ? _hash(newPassword) : user.passwordHash,
      'telephone': user.telephone,
      'adresse': user.adresse,
      'role': user.role,
      'photo_path': user.photoPath,
      'photo_url': photoUrl,
      'updated_at': now,
      'synced': false,
    };

    await usersStore.record(user.id!).update(db, updateData);

    // Le superuser est local uniquement : pas de sync Firebase
    if (user.isSuperUser) return;

    if (ConnectivityService.instance.isConnected) {
      final record = await usersStore.record(user.id!).get(db);
      final firebaseId = record?['firebase_id'] as String?;
      final fbData = _toFirebase(
        {...updateData, 'created_at': record?['created_at']},
        user.id!,
      );
      try {
        final String resolvedId;
        if (firebaseId != null) {
          // Document Firebase existant → mise à jour directe
          await FirebaseService.instance.updateDocument(
            FirebaseService.kUsers, firebaseId, fbData,
          );
          resolvedId = firebaseId;
        } else {
          // Utilisateur jamais envoyé à Firebase (créé hors-ligne) :
          // chercher par email pour éviter les doublons, puis créer ou lier.
          final fb = FirebaseService.instance;
          final existingId = await fb.findUserByEmail(updateData['email'] as String);
          resolvedId = existingId != null
              ? (await fb.updateDocument(FirebaseService.kUsers, existingId, fbData)
                  .then((_) => existingId))
              : await fb.addDocument(FirebaseService.kUsers, fbData);
        }
        await usersStore.record(user.id!).update(db, {
          'synced': true,
          'firebase_id': resolvedId,
        });
      } catch (e) {
        debugPrint('[UserRepository] Échec sync Firebase à la mise à jour (id=${user.id}): $e');
      }
    }
  }

  Future<void> delete(int id) async {
    final db = await _db;
    await DatabaseHelper.instance.markDeletedPendingSync(usersStore, id, db);

    if (ConnectivityService.instance.isConnected) {
      final record = await usersStore.record(id).get(db);
      final firebaseId = record?['firebase_id'] as String?;
      if (firebaseId != null) {
        try {
          await FirebaseService.instance
              .deleteDocument(FirebaseService.kUsers, firebaseId);
          await usersStore.record(id).delete(db);
        } catch (e) {
          debugPrint('[UserRepository] Échec suppression Firebase (id=$id): $e');
        }
      }
    }
  }

  Future<bool> emailExists(String email, {int? excludeId}) async {
    final db = await _db;
    final records = await usersStore.find(db,
        finder: Finder(
            filter: Filter.and([
          Filter.equals('email', email.trim().toLowerCase()),
          Filter.notEquals('deleted', true),
        ])));
    if (excludeId != null) return records.any((r) => r.key != excludeId);
    return records.isNotEmpty;
  }
}
