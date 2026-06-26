import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../users/presentation/providers/user_provider.dart';
import '../providers/dashboard_provider.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final usersAsync = ref.watch(usersListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tableau de bord'),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(dashboardStatsProvider);
              ref.invalidate(usersListProvider);
            },
          ),
        ],
      ),
      body: statsAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(message: e.toString()),
        data: (stats) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Cartes résumé ─────────────────────────────────────────────
              Row(
                children: [
                  _SummaryCard(
                    label: 'Surveillances',
                    value: '${stats.totalSurveillances}',
                    icon: Icons.monitor_heart,
                    color: AppColors.monitoringColor,
                  ),
                  const SizedBox(width: 10),
                  _SummaryCard(
                    label: 'Parcelles infestées',
                    value: '${stats.infectedParcelles}',
                    icon: Icons.landscape,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 10),
                  _SummaryCard(
                    label: 'Agents actifs',
                    value: '${stats.activeAgents}',
                    icon: Icons.people,
                    color: AppColors.userColor,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Intensité moyenne globale
              if (stats.totalSurveillances > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: _intensityColor(stats.avgIntensity.round()).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _intensityColor(stats.avgIntensity.round()).withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.analytics,
                          color: _intensityColor(stats.avgIntensity.round()), size: 22),
                      const SizedBox(width: 10),
                      Text(
                        'Intensité moyenne globale : ${stats.avgIntensity.toStringAsFixed(2)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: _intensityColor(stats.avgIntensity.round()),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 20),

              // ── Tendance 7 jours ──────────────────────────────────────────
              const _SectionTitle(
                  icon: Icons.show_chart, label: 'Activité des 7 derniers jours'),
              const SizedBox(height: 8),
              _WeekChart(stats.weekStats),
              const SizedBox(height: 24),

              // ── Ravageurs ─────────────────────────────────────────────────
              if (stats.pestStats.isNotEmpty) ...[
                const _SectionTitle(
                    icon: Icons.bug_report, label: 'Évolution par ravageur'),
                const SizedBox(height: 8),
                ...stats.pestStats.take(8).map((p) => _HBarItem(
                      label: p.name,
                      count: p.count,
                      maxCount: stats.pestStats.first.count,
                      avgIntensity: p.avgIntensity,
                    )),
                const SizedBox(height: 24),
              ],

              // ── Parcelles ─────────────────────────────────────────────────
              if (stats.parcelleStats.isNotEmpty) ...[
                const _SectionTitle(
                    icon: Icons.landscape, label: 'Niveau d\'infestation par parcelle'),
                const SizedBox(height: 8),
                ...stats.parcelleStats.take(8).map((p) => _HBarItem(
                      label: p.reference,
                      count: p.count,
                      maxCount: stats.parcelleStats.isNotEmpty
                          ? stats.parcelleStats
                              .map((x) => x.count)
                              .reduce((a, b) => a > b ? a : b)
                          : 1,
                      avgIntensity: p.avgIntensity,
                    )),
                const SizedBox(height: 24),
              ],

              // ── Statistiques opérateurs ───────────────────────────────────
              const _SectionTitle(
                  icon: Icons.people_alt, label: 'Statistiques des opérateurs'),
              const SizedBox(height: 8),
              usersAsync.when(
                loading: () => const LoadingWidget(),
                error: (_, __) => const SizedBox(),
                data: (users) {
                  final agents = users.where((u) => u.role == 'agent').toList();
                  final admins = users.where((u) => u.role == 'admin').toList();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          _UserCountChip(
                              label: 'Administrateurs',
                              count: admins.length,
                              color: AppColors.error),
                          const SizedBox(width: 10),
                          _UserCountChip(
                              label: 'Agents', count: agents.length, color: AppColors.primary),
                        ],
                      ),
                      if (stats.agentStats.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text('Surveillances par agent',
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.textSecondary)),
                        const SizedBox(height: 6),
                        ...stats.agentStats.map((a) => _AgentRow(
                              name: a.name,
                              count: a.count,
                              role: a.role,
                              maxCount: stats.agentStats.first.count,
                            )),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Color _intensityColor(int v) {
    switch (v.clamp(0, 5)) {
      case 0: return AppColors.success;
      case 1: return AppColors.secondary;
      case 2: return AppColors.accent;
      case 3: return AppColors.warning;
      case 4: return AppColors.ravageurColor;
      default: return AppColors.error;
    }
  }
}

// ── Composants ────────────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String label;
  const _SectionTitle({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(width: 8),
          Text(label,
              style: const TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.textPrimary)),
        ],
      );
}

class _SummaryCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  const _SummaryCard(
      {required this.label, required this.value, required this.icon, required this.color});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.3)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 6),
              Text(value,
                  style: TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 22, color: color)),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10, color: AppColors.textSecondary)),
            ],
          ),
        ),
      );
}

class _WeekChart extends StatelessWidget {
  final List<DayStat> stats;
  const _WeekChart(this.stats);

  @override
  Widget build(BuildContext context) {
    final maxCount = stats.fold<int>(1, (m, s) => s.count > m ? s.count : m);
    final dayFmt = DateFormat('E', 'fr');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: stats.map((d) {
          final h = maxCount > 0 ? (d.count / maxCount * 80).clamp(4.0, 80.0) : 4.0;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (d.count > 0)
                    Text('${d.count}',
                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 2),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    height: h,
                    decoration: BoxDecoration(
                      color: d.count > 0
                          ? AppColors.monitoringColor
                          : AppColors.divider,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    dayFmt.format(d.date),
                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _HBarItem extends StatelessWidget {
  final String label;
  final int count;
  final int maxCount;
  final double avgIntensity;
  const _HBarItem(
      {required this.label,
      required this.count,
      required this.maxCount,
      required this.avgIntensity});

  Color get _barColor {
    final i = avgIntensity.round().clamp(0, 5);
    const colors = [
      AppColors.success,
      AppColors.secondary,
      AppColors.accent,
      AppColors.warning,
      Color(0xFFFF5722),
      AppColors.error,
    ];
    return colors[i];
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            SizedBox(
              width: 80,
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Stack(
                children: [
                  Container(height: 22, decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(4),
                  )),
                  FractionallySizedBox(
                    widthFactor: maxCount > 0 ? count / maxCount : 0,
                    child: Container(
                      height: 22,
                      decoration: BoxDecoration(
                        color: _barColor.withValues(alpha: 0.75),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$count obs. · ⌀ ${avgIntensity.toStringAsFixed(1)}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: count / (maxCount == 0 ? 1 : maxCount) > 0.4
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _AgentRow extends StatelessWidget {
  final String name;
  final int count;
  final String role;
  final int maxCount;
  const _AgentRow(
      {required this.name, required this.count, required this.role, required this.maxCount});

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == 'admin';
    final color = isAdmin ? AppColors.error : AppColors.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: Text(name,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Stack(
              children: [
                Container(height: 18, decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(3),
                )),
                FractionallySizedBox(
                  widthFactor: maxCount > 0 ? count / maxCount : 0,
                  child: Container(
                    height: 18,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text('$count',
              style: TextStyle(
                  fontWeight: FontWeight.bold, fontSize: 12, color: color)),
        ],
      ),
    );
  }
}

class _UserCountChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  const _UserCountChip({required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person, color: color, size: 18),
            const SizedBox(width: 6),
            Text('$count $label',
                style: TextStyle(
                    color: color, fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      );
}
