import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/culture_model.dart';
import '../../data/repositories/culture_repository.dart';

final cultureRepositoryProvider = Provider<CultureRepository>((ref) => CultureRepository());

final culturesListProvider = FutureProvider<List<CultureModel>>((ref) async {
  return ref.read(cultureRepositoryProvider).getAll();
});

final varietesByCultureProvider = FutureProvider.family<List<VarieteModel>, int>((ref, cultureId) async {
  return ref.read(cultureRepositoryProvider).getVarietesByCulture(cultureId);
});
