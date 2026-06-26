import 'package:sembast/sembast.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/firebase_service.dart';
import '../models/culture_model.dart';

class CultureRepository {
  Future<Database> get _db async => DatabaseHelper.instance.database;

  CultureModel _cultureFromRecord(RecordSnapshot<int, Map<String, Object?>> r,
          {List<VarieteModel> varietes = const []}) =>
      CultureModel.fromMap({...r.value, 'id': r.key}, varietes: varietes);

  VarieteModel _varieteFromRecord(RecordSnapshot<int, Map<String, Object?>> r) =>
      VarieteModel.fromMap({...r.value, 'id': r.key});

  Future<List<CultureModel>> getAll() async {
    final db = await _db;
    final cultures = await culturesStore.find(db,
        finder: Finder(sortOrders: [SortOrder('nom')]));
    final result = <CultureModel>[];
    for (final c in cultures) {
      final varietes = await varietesStore.find(db,
          finder: Finder(
              filter: Filter.equals('culture_id', c.key),
              sortOrders: [SortOrder('nom')]));
      result.add(_cultureFromRecord(c,
          varietes: varietes.map(_varieteFromRecord).toList()));
    }
    return result;
  }

  Future<CultureModel?> getById(int id) async {
    final db = await _db;
    final value = await culturesStore.record(id).get(db);
    if (value == null) return null;
    final varietes = await varietesStore.find(db,
        finder: Finder(
            filter: Filter.equals('culture_id', id),
            sortOrders: [SortOrder('nom')]));
    return CultureModel.fromMap({...value, 'id': id},
        varietes: varietes.map(_varieteFromRecord).toList());
  }

  static const _sync = {'synced': false, 'firebase_id': null, 'deleted': false};

  Future<int> insertCulture(CultureModel culture) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final data = {'nom': culture.nom, 'created_at': now, 'updated_at': now, ..._sync};
    final id = await culturesStore.add(db, data);
    if (ConnectivityService.instance.isConnected) {
      try {
        final fbId = await FirebaseService.instance.addDocument(
          FirebaseService.kCultures, {'nom': culture.nom, 'created_at': now, 'updated_at': now, 'local_id': id});
        await culturesStore.record(id).update(db, {'synced': true, 'firebase_id': fbId});
      } catch (_) {}
    }
    return id;
  }

  Future<void> updateCulture(CultureModel culture) async {
    if (culture.id == null) throw ArgumentError('Impossible de mettre à jour une culture sans id');
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await culturesStore.record(culture.id!).update(db, {'nom': culture.nom, 'updated_at': now, 'synced': false});
    if (ConnectivityService.instance.isConnected) {
      final rec = await culturesStore.record(culture.id!).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.updateDocument(FirebaseService.kCultures, fbId,
              {'nom': culture.nom, 'updated_at': now, 'local_id': culture.id});
          await culturesStore.record(culture.id!).update(db, {'synced': true});
        } catch (_) {}
      }
    }
  }

  Future<void> deleteCulture(int id) async {
    final db = await _db;
    await DatabaseHelper.instance.markDeletedPendingSync(culturesStore, id, db);
    if (ConnectivityService.instance.isConnected) {
      final rec = await culturesStore.record(id).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.deleteDocument(FirebaseService.kCultures, fbId);
          await culturesStore.record(id).delete(db);
        } catch (_) {}
      }
    }
    final varietes = await varietesStore.find(db,
        finder: Finder(filter: Filter.equals('culture_id', id)));
    for (final v in varietes) {
      await deleteVariete(v.key);
    }
  }

  Future<int> insertVariete(VarieteModel variete) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final data = {
      'nom': variete.nom, 'culture_id': variete.cultureId,
      'created_at': now,
      if (variete.colorValue != null) 'color_value': variete.colorValue,
      ..._sync,
    };
    final id = await varietesStore.add(db, data);
    if (ConnectivityService.instance.isConnected) {
      try {
        final fbId = await FirebaseService.instance.addDocument(
          FirebaseService.kVarietes,
          {'nom': variete.nom, 'culture_id': variete.cultureId, 'created_at': now,
           if (variete.colorValue != null) 'color_value': variete.colorValue, 'local_id': id});
        await varietesStore.record(id).update(db, {'synced': true, 'firebase_id': fbId});
      } catch (_) {}
    }
    return id;
  }

  Future<void> updateVariete(VarieteModel variete) async {
    if (variete.id == null) throw ArgumentError('Impossible de mettre à jour une variété sans id');
    final db = await _db;
    final updateData = {'nom': variete.nom, 'culture_id': variete.cultureId,
        'color_value': variete.colorValue, 'synced': false};
    await varietesStore.record(variete.id!).update(db, updateData);
    if (ConnectivityService.instance.isConnected) {
      final rec = await varietesStore.record(variete.id!).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.updateDocument(FirebaseService.kVarietes, fbId,
              {'nom': variete.nom, 'culture_id': variete.cultureId,
               'color_value': variete.colorValue, 'local_id': variete.id});
          await varietesStore.record(variete.id!).update(db, {'synced': true});
        } catch (_) {}
      }
    }
  }

  Future<void> deleteVariete(int id) async {
    final db = await _db;
    await DatabaseHelper.instance.markDeletedPendingSync(varietesStore, id, db);
    if (ConnectivityService.instance.isConnected) {
      final rec = await varietesStore.record(id).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.deleteDocument(FirebaseService.kVarietes, fbId);
          await varietesStore.record(id).delete(db);
        } catch (_) {}
      }
    }
  }

  Future<List<VarieteModel>> getVarietesByCulture(int cultureId) async {
    final db = await _db;
    final records = await varietesStore.find(db,
        finder: Finder(
            filter: Filter.equals('culture_id', cultureId),
            sortOrders: [SortOrder('nom')]));
    return records.map(_varieteFromRecord).toList();
  }
}
