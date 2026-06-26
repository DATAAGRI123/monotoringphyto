import 'package:sembast/sembast.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/firebase_service.dart';
import '../models/parcelle_model.dart';

class ParcelleRepository {
  Future<Database> get _db async => DatabaseHelper.instance.database;

  Future<ParcelleModel> _enrich(
      Database db, RecordSnapshot<int, Map<String, Object?>> r) async {
    final data = {...r.value, 'id': r.key};

    if (data['culture_id'] != null) {
      final c = await culturesStore.record(data['culture_id'] as int).get(db);
      data['culture_nom'] = c?['nom'];
    }
    if (data['variete_id'] != null) {
      final v = await varietesStore.record(data['variete_id'] as int).get(db);
      data['variete_nom'] = v?['nom'];
      data['variete_color_value'] = v?['color_value'];
    }
    return ParcelleModel.fromMap(data);
  }

  Future<List<ParcelleModel>> getAll() async {
    final db = await _db;
    // Exclure les enregistrements marqués comme supprimés
    final records = await parcellesStore.find(
      db,
      finder: Finder(
        filter: Filter.notEquals('deleted', true),
        sortOrders: [SortOrder('reference')],
      ),
    );
    return Future.wait(records.map((r) => _enrich(db, r)));
  }

  Future<ParcelleModel?> getById(int id) async {
    final db = await _db;
    final record = await parcellesStore.record(id).getSnapshot(db);
    if (record == null) return null;
    return _enrich(db, record);
  }

  Future<int> insert(ParcelleModel parcelle) async {
    final db  = await _db;
    final now = DateTime.now().toIso8601String();

    // 1️⃣ Sauvegarde locale (toujours)
    final id = await parcellesStore.add(db, {
      'reference':     parcelle.reference,
      'superficie':    parcelle.superficie,
      'culture_id':    parcelle.cultureId,
      'variete_id':    parcelle.varieteId,
      'nombre_plants': parcelle.nombrePlants,
      'coordinates':   parcelle.coordinates,
      'created_at':    now,
      'updated_at':    now,
      'synced':        false,   // ← en attente de sync
      'firebase_id':   null,
      'deleted':       false,
    });

    // 2️⃣ Si connecté → envoi immédiat à Firebase
    if (ConnectivityService.instance.isConnected) {
      try {
        final firebaseId = await FirebaseService.instance.addDocument(
          FirebaseService.kParcelles,
          {
            'reference':     parcelle.reference,
            'superficie':    parcelle.superficie,
            'culture_id':    parcelle.cultureId,
            'variete_id':    parcelle.varieteId,
            'nombre_plants': parcelle.nombrePlants,
            'coordinates':   parcelle.coordinates,
            'created_at':    now,
            'updated_at':    now,
            'local_id':      id,
          },
        );
        await parcellesStore.record(id).update(db, {
          'synced':      true,
          'firebase_id': firebaseId,
        });
      } catch (_) {
        // Échec Firebase → sera retenté par SyncService
      }
    }

    return id;
  }

  Future<void> update(ParcelleModel parcelle) async {
    if (parcelle.id == null) {
      throw ArgumentError('Impossible de mettre à jour une parcelle sans id');
    }
    final db  = await _db;
    final now = DateTime.now().toIso8601String();

    final updateData = {
      'reference':     parcelle.reference,
      'superficie':    parcelle.superficie,
      'culture_id':    parcelle.cultureId,
      'variete_id':    parcelle.varieteId,
      'nombre_plants': parcelle.nombrePlants,
      'coordinates':   parcelle.coordinates,
      'updated_at':    now,
      'synced':        false,  // ← marqué à re-synchroniser
    };

    // 1️⃣ Mise à jour locale
    await parcellesStore.record(parcelle.id!).update(db, updateData);

    // 2️⃣ Si connecté → envoi immédiat à Firebase
    if (ConnectivityService.instance.isConnected) {
      final record = await parcellesStore.record(parcelle.id!).get(db);
      final firebaseId = record?['firebase_id'] as String?;
      if (firebaseId != null) {
        try {
          await FirebaseService.instance.updateDocument(
            FirebaseService.kParcelles,
            firebaseId,
            {...updateData, 'local_id': parcelle.id},
          );
          await parcellesStore.record(parcelle.id!).update(db, {'synced': true});
        } catch (_) {
          // Sera retenté par SyncService
        }
      }
    }
  }

  Future<void> delete(int id) async {
    final db = await _db;
    await DatabaseHelper.instance
        .markDeletedPendingSync(parcellesStore, id, db);

    // Si connecté → suppression immédiate sur Firebase
    if (ConnectivityService.instance.isConnected) {
      final record = await parcellesStore.record(id).get(db);
      final firebaseId = record?['firebase_id'] as String?;
      if (firebaseId != null) {
        try {
          await FirebaseService.instance
              .deleteDocument(FirebaseService.kParcelles, firebaseId);
          // Suppression locale définitive après sync réussie
          await parcellesStore.record(id).delete(db);
        } catch (_) {
          // Sera retenté par SyncService
        }
      }
    }
  }
}
