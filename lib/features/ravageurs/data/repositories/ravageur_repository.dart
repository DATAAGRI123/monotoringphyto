import 'package:sembast/sembast.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/storage_service.dart';
import '../models/ravageur_model.dart';

class RavageurRepository {
  Future<Database> get _db async => DatabaseHelper.instance.database;

  RavageurModel _fromRecord(RecordSnapshot<int, Map<String, Object?>> r,
          {List<int> cultureIds = const []}) =>
      RavageurModel.fromMap({...r.value, 'id': r.key},
          cultureIds: cultureIds);

  Future<List<int>> _getCultureIds(Database db, int ravageurId) async {
    final links = await cultureRavageurStore.find(db,
        finder:
            Finder(filter: Filter.equals('ravageur_id', ravageurId)));
    return links
        .map((r) => r.value['culture_id'] as int?)
        .whereType<int>()
        .toList();
  }

  Future<List<RavageurModel>> getAll() async {
    final db = await _db;
    final records = await ravageursStore.find(db,
        finder: Finder(sortOrders: [SortOrder('nom')]));
    final result = <RavageurModel>[];
    for (final r in records) {
      final ids = await _getCultureIds(db, r.key);
      result.add(_fromRecord(r, cultureIds: ids));
    }
    return result;
  }

  Future<RavageurModel?> getById(int id) async {
    final db = await _db;
    final value = await ravageursStore.record(id).get(db);
    if (value == null) return null;
    final ids = await _getCultureIds(db, id);
    return RavageurModel.fromMap({...value, 'id': id}, cultureIds: ids);
  }

  static const _sync = {'synced': false, 'firebase_id': null, 'deleted': false};

  Future<int> insert(RavageurModel ravageur) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final data = {
      'nom': ravageur.nom, 'description': ravageur.description,
      'photo_path': ravageur.photoPath, 'photo_url': ravageur.photoUrl,
      'created_at': now, 'updated_at': now, ..._sync,
    };
    final id = await ravageursStore.add(db, data);
    await _saveCultureLinks(db, id, ravageur.cultureIds);

    // Upload photo avec l'id local définitif
    String? photoUrl = ravageur.photoUrl;
    if (ravageur.photoPath != null && ConnectivityService.instance.isConnected) {
      photoUrl = await StorageService.instance.uploadFile(
        ravageur.photoPath!,
        StorageService.ravageurPhotoPath(id),
      );
      if (photoUrl != null) {
        await ravageursStore.record(id).update(db, {'photo_url': photoUrl});
      }
    }

    if (ConnectivityService.instance.isConnected) {
      try {
        final fbId = await FirebaseService.instance.addDocument(
          FirebaseService.kRavageurs,
          {'nom': ravageur.nom, 'description': ravageur.description,
           'photo_url': photoUrl, 'created_at': now, 'updated_at': now,
           'culture_ids': ravageur.cultureIds, 'local_id': id});
        await ravageursStore.record(id).update(db, {'synced': true, 'firebase_id': fbId});
      } catch (_) {}
    }
    return id;
  }

  Future<void> update(RavageurModel ravageur) async {
    if (ravageur.id == null) throw ArgumentError('Impossible de mettre à jour un ravageur sans id');
    final db = await _db;
    final now = DateTime.now().toIso8601String();

    // Upload photo si nouvelle photo locale sans URL Firebase
    String? photoUrl = ravageur.photoUrl;
    if (ravageur.photoPath != null &&
        ravageur.photoUrl == null &&
        ConnectivityService.instance.isConnected) {
      photoUrl = await StorageService.instance.uploadFile(
        ravageur.photoPath!,
        StorageService.ravageurPhotoPath(ravageur.id!),
      );
    }

    await ravageursStore.record(ravageur.id!).update(db, {
      'nom': ravageur.nom, 'description': ravageur.description,
      'photo_path': ravageur.photoPath, 'photo_url': photoUrl,
      'updated_at': now, 'synced': false,
    });
    final old = await cultureRavageurStore.find(db,
        finder: Finder(filter: Filter.equals('ravageur_id', ravageur.id!)));
    for (final r in old) { await cultureRavageurStore.record(r.key).delete(db); }
    await _saveCultureLinks(db, ravageur.id!, ravageur.cultureIds);

    if (ConnectivityService.instance.isConnected) {
      final rec = await ravageursStore.record(ravageur.id!).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.updateDocument(FirebaseService.kRavageurs, fbId,
              {'nom': ravageur.nom, 'description': ravageur.description,
               'photo_url': photoUrl, 'updated_at': now,
               'culture_ids': ravageur.cultureIds, 'local_id': ravageur.id});
          await ravageursStore.record(ravageur.id!).update(db, {'synced': true});
        } catch (_) {}
      }
    }
  }

  Future<void> delete(int id) async {
    final db = await _db;
    await DatabaseHelper.instance.markDeletedPendingSync(ravageursStore, id, db);
    if (ConnectivityService.instance.isConnected) {
      final rec = await ravageursStore.record(id).get(db);
      final fbId = rec?['firebase_id'] as String?;
      if (fbId != null) {
        try {
          await FirebaseService.instance.deleteDocument(FirebaseService.kRavageurs, fbId);
          await ravageursStore.record(id).delete(db);
        } catch (_) {}
      }
    }
    final links = await cultureRavageurStore.find(db,
        finder: Finder(filter: Filter.equals('ravageur_id', id)));
    for (final r in links) { await cultureRavageurStore.record(r.key).delete(db); }
  }

  Future<void> _saveCultureLinks(
      Database db, int ravageurId, List<int> cultureIds) async {
    for (final cId in cultureIds) {
      await cultureRavageurStore
          .add(db, {'ravageur_id': ravageurId, 'culture_id': cId});
    }
  }
}
