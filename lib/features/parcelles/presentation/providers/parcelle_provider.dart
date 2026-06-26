import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/parcelle_model.dart';
import '../../data/repositories/parcelle_repository.dart';

final parcelleRepositoryProvider = Provider<ParcelleRepository>((ref) => ParcelleRepository());

final parcellesListProvider = FutureProvider<List<ParcelleModel>>((ref) async {
  return ref.read(parcelleRepositoryProvider).getAll();
});
