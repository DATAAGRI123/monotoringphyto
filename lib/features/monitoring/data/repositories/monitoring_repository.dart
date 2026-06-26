import 'package:sembast/sembast.dart';
import '../../../../core/database/database_helper.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/firebase_service.dart';
import '../../../../core/services/storage_service.dart';
import '../models/monitoring_model.dart';

class MonitoringRepository {
  Future<Database> get _db async => DatabaseHelper.instance.database;

  Future<SurveillanceModel> _enrich(
      Database db, RecordSnapshot<int, Map<String, Object?>> r) async {
    final data = {...r.value, 'id': r.key};

    if (data['parcelle_id'] != null) {
      final p =
          await parcellesStore.record(data['parcelle_id'] as int).get(db);
      data['parcelle_ref'] = p?['reference'];
      final cultureId = p?['culture_id'];
      if (cultureId != null) {
        data['culture_id'] = cultureId;
        final c = await culturesStore.record(cultureId as int).get(db);
        data['culture_nom'] = c?['nom'];
      }
    }
    if (data['ravageur_id'] != null) {
      final rv =
          await ravageursStore.record(data['ravageur_id'] as int).get(db);
      data['ravageur_nom'] = rv?['nom'];
      data['ravageur_photo_path'] = rv?['photo_path'];
    }
    if (data['user_id'] != null) {
      final u = await usersStore.record(data['user_id'] as int).get(db);
      data['user_nom'] = u?['nom'];
    }

    final imgs = await surveillanceImagesStore.find(db,
        finder: Finder(filter: Filter.equals('surveillance_id', r.key)));
    final paths = imgs
        .map((i) => i.value['image_path'] as String?)
        .whereType<String>()
        .toList();
    final urls = imgs
        .map((i) => i.value['image_url'] as String?)
        .whereType<String>()
        .toList();

    return SurveillanceModel.fromMap(data, imagePaths: paths, imageUrls: urls);
  }

  Future<List<SurveillanceModel>> getAll() async {
    final db = await _db;
    // Exclure les enregistrements marqués supprimés
    final records = await surveillancesStore.find(
      db,
      finder: Finder(
        filter: Filter.notEquals('deleted', true),
        sortOrders: [SortOrder('created_at', false)],
      ),
    );
    return Future.wait(records.map((r) => _enrich(db, r)));
  }

  Future<int> insert(SurveillanceModel s) async {
    final db  = await _db;
    final now = DateTime.now().toIso8601String();

    final payload = {
      'parcelle_id':      s.parcelleId,
      'ravageur_id':      s.ravageurId,
      'user_id':          s.userId,
      'intensite':        s.intensite,
      'voie':             s.voie,
      'coordonnees_x':    s.coordonneesX,
      'coordonnees_y':    s.coordonneesY,
      'date_surveillance': s.dateSurveillance ?? now,
      'created_at':       now,
    };

    // 1️⃣ Sauvegarde locale
    final id = await surveillancesStore.add(db, {
      ...payload,
      'synced':      false,
      'firebase_id': null,
      'deleted':     false,
    });

    // Images locales + upload Firebase Storage si connecté
    final imageUrls = <String>[];
    for (var i = 0; i < s.imagePaths.length; i++) {
      final path = s.imagePaths[i];
      String? imageUrl;
      if (ConnectivityService.instance.isConnected) {
        imageUrl = await StorageService.instance.uploadFile(
          path,
          StorageService.surveillanceImagePath(id, i),
        );
      }
      await surveillanceImagesStore.add(db, {
        'surveillance_id': id,
        'image_path': path,
        'image_url': imageUrl,
      });
      if (imageUrl != null) imageUrls.add(imageUrl);
    }

    // 2️⃣ Si connecté → envoi immédiat à Firebase
    if (ConnectivityService.instance.isConnected) {
      try {
        final firebaseId = await FirebaseService.instance.addDocument(
          FirebaseService.kSurveillances,
          {
            ...payload,
            'image_urls': imageUrls,
            'local_id':   id,
          },
        );
        await surveillancesStore.record(id).update(db, {
          'synced':      true,
          'firebase_id': firebaseId,
        });
      } catch (_) {
        // Sera retenté par SyncService
      }
    }

    return id;
  }

  Future<void> delete(int id) async {
    final db = await _db;

    // Supprime les images locales immédiatement
    final imgs = await surveillanceImagesStore.find(
      db,
      finder: Finder(filter: Filter.equals('surveillance_id', id)),
    );
    for (final img in imgs) {
      await surveillanceImagesStore.record(img.key).delete(db);
    }

    // Marque la surveillance pour suppression différée si elle est sur Firebase
    await DatabaseHelper.instance
        .markDeletedPendingSync(surveillancesStore, id, db);

    // Si connecté → suppression immédiate sur Firebase
    if (ConnectivityService.instance.isConnected) {
      final record = await surveillancesStore.record(id).get(db);
      final firebaseId = record?['firebase_id'] as String?;
      if (firebaseId != null) {
        try {
          await FirebaseService.instance
              .deleteDocument(FirebaseService.kSurveillances, firebaseId);
          await surveillancesStore.record(id).delete(db);
        } catch (_) {
          // Sera retenté par SyncService
        }
      }
    }
  }
}
