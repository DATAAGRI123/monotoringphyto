import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/monitoring_model.dart';
import '../../data/repositories/monitoring_repository.dart';

final monitoringRepositoryProvider = Provider<MonitoringRepository>((ref) => MonitoringRepository());

final surveillancesListProvider = FutureProvider<List<SurveillanceModel>>((ref) async {
  return ref.read(monitoringRepositoryProvider).getAll();
});
