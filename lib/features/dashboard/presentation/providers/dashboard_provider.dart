import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../monitoring/data/models/monitoring_model.dart';
import '../../../monitoring/presentation/providers/monitoring_provider.dart';
import '../../../users/presentation/providers/user_provider.dart';

class PestStat {
  final String name;
  final int count;
  final double avgIntensity;
  PestStat({required this.name, required this.count, required this.avgIntensity});
}

class ParcelleStat {
  final String reference;
  final int count;
  final double avgIntensity;
  ParcelleStat({required this.reference, required this.count, required this.avgIntensity});
}

class AgentStat {
  final String name;
  final int count;
  final String role;
  AgentStat({required this.name, required this.count, required this.role});
}

class DayStat {
  final DateTime date;
  final int count;
  DayStat({required this.date, required this.count});
}

class DashboardStats {
  final int totalSurveillances;
  final int infectedParcelles;
  final int activeAgents;
  final double avgIntensity;
  final List<PestStat> pestStats;
  final List<ParcelleStat> parcelleStats;
  final List<AgentStat> agentStats;
  final List<DayStat> weekStats;

  const DashboardStats({
    required this.totalSurveillances,
    required this.infectedParcelles,
    required this.activeAgents,
    required this.avgIntensity,
    required this.pestStats,
    required this.parcelleStats,
    required this.agentStats,
    required this.weekStats,
  });
}

final dashboardStatsProvider = FutureProvider<DashboardStats>((ref) async {
  final surveillances = await ref.watch(surveillancesListProvider.future);
  final users = await ref.watch(usersListProvider.future);

  if (surveillances.isEmpty) {
    final weekStats = List.generate(7, (i) {
      final day = DateTime.now().subtract(Duration(days: 6 - i));
      return DayStat(date: DateTime(day.year, day.month, day.day), count: 0);
    });
    return DashboardStats(
      totalSurveillances: 0,
      infectedParcelles: 0,
      activeAgents: 0,
      avgIntensity: 0,
      pestStats: [],
      parcelleStats: [],
      agentStats: [],
      weekStats: weekStats,
    );
  }

  final total = surveillances.length;
  final avgInt = surveillances.fold<double>(0, (sum, s) => sum + s.intensite) / total;
  final infectedParcelles = surveillances
      .where((s) => s.parcelleId != null)
      .map((s) => s.parcelleId!)
      .toSet()
      .length;
  final activeAgents = surveillances
      .where((s) => s.userId != null)
      .map((s) => s.userId!)
      .toSet()
      .length;

  // Stats par ravageur
  final byPest = <String, List<SurveillanceModel>>{};
  for (final s in surveillances) {
    byPest.putIfAbsent(s.ravageurNom ?? 'Inconnu', () => []).add(s);
  }
  final pestStats = byPest.entries.map((e) {
    final avg = e.value.fold<double>(0, (sum, s) => sum + s.intensite) / e.value.length;
    return PestStat(name: e.key, count: e.value.length, avgIntensity: avg);
  }).toList()
    ..sort((a, b) => b.count.compareTo(a.count));

  // Stats par parcelle
  final byParcelle = <String, List<SurveillanceModel>>{};
  for (final s in surveillances.where((s) => s.parcelleRef != null)) {
    byParcelle.putIfAbsent(s.parcelleRef!, () => []).add(s);
  }
  final parcelleStats = byParcelle.entries.map((e) {
    final avg = e.value.fold<double>(0, (sum, s) => sum + s.intensite) / e.value.length;
    return ParcelleStat(reference: e.key, count: e.value.length, avgIntensity: avg);
  }).toList()
    ..sort((a, b) => b.avgIntensity.compareTo(a.avgIntensity));

  // Stats par agent
  final byAgent = <int, List<SurveillanceModel>>{};
  for (final s in surveillances.where((s) => s.userId != null)) {
    byAgent.putIfAbsent(s.userId!, () => []).add(s);
  }
  final agentStats = byAgent.entries.map((e) {
    final srv = e.value.first;
    final user = users.where((u) => u.id == e.key).firstOrNull;
    return AgentStat(
      name: srv.userNom ?? user?.nom ?? 'Agent #${e.key}',
      count: e.value.length,
      role: user?.role ?? 'agent',
    );
  }).toList()
    ..sort((a, b) => b.count.compareTo(a.count));

  // Tendance 7 jours
  final now = DateTime.now();
  final weekStats = List.generate(7, (i) {
    final day = now.subtract(Duration(days: 6 - i));
    final dayStart = DateTime(day.year, day.month, day.day);
    final dayEnd = dayStart.add(const Duration(days: 1));
    final count = surveillances.where((s) {
      if (s.dateSurveillance == null) return false;
      final d = DateTime.tryParse(s.dateSurveillance!);
      return d != null && !d.isBefore(dayStart) && d.isBefore(dayEnd);
    }).length;
    return DayStat(date: dayStart, count: count);
  });

  return DashboardStats(
    totalSurveillances: total,
    infectedParcelles: infectedParcelles,
    activeAgents: activeAgents,
    avgIntensity: avgInt,
    pestStats: pestStats,
    parcelleStats: parcelleStats,
    agentStats: agentStats,
    weekStats: weekStats,
  );
});
