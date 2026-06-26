import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/ravageur_model.dart';
import '../../data/repositories/ravageur_repository.dart';

final ravageurRepositoryProvider = Provider<RavageurRepository>((ref) => RavageurRepository());

final ravageursListProvider = FutureProvider<List<RavageurModel>>((ref) async {
  return ref.read(ravageurRepositoryProvider).getAll();
});
