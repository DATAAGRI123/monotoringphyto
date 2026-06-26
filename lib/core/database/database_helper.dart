import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast_web/sembast_web.dart';

// ─── Store definitions (global, shared across repositories) ──────────────────
final usersStore             = intMapStoreFactory.store('users');
final culturesStore          = intMapStoreFactory.store('cultures');
final varietesStore          = intMapStoreFactory.store('varietes');
final ravageursStore         = intMapStoreFactory.store('ravageurs');
final cultureRavageurStore   = intMapStoreFactory.store('culture_ravageur');
final parcellesStore         = intMapStoreFactory.store('parcelles');
final surveillancesStore     = intMapStoreFactory.store('surveillances');
final surveillanceImagesStore = intMapStoreFactory.store('surveillance_images');

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._internal();
  static Database? _database;

  DatabaseHelper._internal();

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final Database db;
    if (kIsWeb) {
      db = await databaseFactoryWeb.openDatabase('phyto_monitor.db');
    } else {
      final dir = await getApplicationDocumentsDirectory();
      db = await databaseFactoryIo
          .openDatabase(join(dir.path, 'phyto_monitor.db'));
    }
    await _seed(db);
    await _migrate(db);
    return db;
  }

  /// Migration v1→v2 : élève le compte admin par défaut au rôle superuser.
  /// Migration v2→v3 : renomme l'email admin@phytomonitor.dz → admin@phytomonitor.ma.
  Future<void> _migrate(Database db) async {
    // v1→v2 : élever l'ancien admin au rôle superuser
    final oldAdmins = await usersStore.find(
      db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('email', 'admin@phytomonitor.dz'),
          Filter.equals('role', 'admin'),
        ]),
      ),
    );
    for (final r in oldAdmins) {
      await usersStore.record(r.key).update(db, {
        'role': 'superuser',
        'nom': 'Super Administrateur',
        'synced': true,
        'firebase_id': null,
      });
    }

    // v2→v3 : mettre à jour l'email du superuser vers le domaine .ma
    final oldEmail = await usersStore.find(
      db,
      finder: Finder(
        filter: Filter.and([
          Filter.equals('email', 'admin@phytomonitor.dz'),
          Filter.equals('role', 'superuser'),
        ]),
      ),
    );
    for (final r in oldEmail) {
      await usersStore.record(r.key).update(db, {
        'email': 'admin@phytomonitor.ma',
        'synced': true,
        'firebase_id': null,
      });
    }
  }

  Future<void> _seed(Database db) async {
    if (await usersStore.count(db) > 0) return;

    final now  = DateTime.now().toIso8601String();
    final hash = sha256.convert(utf8.encode('admin123')).toString();

    // ── Champs de sync communs ────────────────────────────────────────────
    // synced      : false → doit être envoyé à Firebase
    // firebase_id : null  → sera renseigné après la première sync
    // deleted     : false → non supprimé
    const syncFields = <String, dynamic>{
      'synced': false,  // sera uploadé à Firebase au premier démarrage connecté
      'firebase_id': null,
      'deleted': false,
    };

    // Le superuser est local uniquement : synced=true pour ne jamais l'envoyer à Firebase
    await usersStore.add(db, {
      'nom': 'Super Administrateur',
      'email': 'admin@phytomonitor.ma',
      'password_hash': hash,
      'role': 'superuser',
      'telephone': null,
      'adresse': null,
      'created_at': now,
      'updated_at': now,
      'synced': true,
      'firebase_id': null,
      'deleted': false,
    });

    final bleId = await culturesStore.add(db, {
      'nom': 'Blé',
      'created_at': now,
      'updated_at': now,
      ...syncFields,
    });
    final tomId = await culturesStore.add(db, {
      'nom': 'Tomate',
      'created_at': now,
      'updated_at': now,
      ...syncFields,
    });
    final pomId = await culturesStore.add(db, {
      'nom': 'Pomme de terre',
      'created_at': now,
      'updated_at': now,
      ...syncFields,
    });
    await culturesStore.add(db, {
      'nom': 'Maïs',
      'created_at': now,
      'updated_at': now,
      ...syncFields,
    });

    await varietesStore.add(db, {
      'nom': 'Acsad',
      'culture_id': bleId,
      'created_at': now,
      ...syncFields,
    });
    await varietesStore.add(db, {
      'nom': 'Mahon Demias',
      'culture_id': tomId,
      'created_at': now,
      ...syncFields,
    });
    await varietesStore.add(db, {
      'nom': 'Kondor',
      'culture_id': pomId,
      'created_at': now,
      ...syncFields,
    });
  }

  // ── Helpers de synchronisation ────────────────────────────────────────────

  /// Marque un enregistrement comme non synchronisé (à envoyer à Firebase).
  Future<void> markPendingSync(
      StoreRef<int, Map<String, Object?>> store, int id, Database db) async {
    await store.record(id).update(db, {'synced': false});
  }

  /// Marque un enregistrement comme supprimé en attente de sync Firebase.
  Future<void> markDeletedPendingSync(
      StoreRef<int, Map<String, Object?>> store, int id, Database db) async {
    final firebaseId =
        (await store.record(id).get(db))?['firebase_id'] as String?;
    if (firebaseId != null) {
      // A déjà un ID Firebase → on le marque deleted pour sync différée
      await store.record(id).update(db, {'deleted': true, 'synced': false});
    } else {
      // Jamais synchronisé → suppression directe en local
      await store.record(id).delete(db);
    }
  }
}
