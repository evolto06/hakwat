import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/seed_exercises.dart';
import '../../data/stats.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  static const _chevron = Padding(
    padding: EdgeInsets.only(right: 8),
    child: Icon(Icons.chevron_right, color: AppColors.textSecondary),
  );

  @override
  Widget build(BuildContext context) {
    const overall = OverallStat.values;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: tabToolbarHeight,
        leading: const MenuButton(),
        title: const TabTitle('Statistics'),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: listBottomPadding),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: _WeeklyVolumeCard(),
          ),
          const SectionHeader('Overall'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                for (final (index, stat) in overall.indexed)
                  GroupedTile(
                    index: index,
                    count: overall.length,
                    title: Text(stat.label),
                    trailing: _chevron,
                    onTap: () => context.push('/stat/${stat.name}'),
                  ),
              ],
            ),
          ),
          const SectionHeader('By muscle group'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [
                for (final (index, category) in categories.indexed)
                  GroupedTile(
                    index: index,
                    count: categories.length,
                    title: Text(category),
                    trailing: _chevron,
                    onTap: () => context.push('/category/$category'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// This week's volume over a strip of the last twelve weeks, the newest in
/// plate yellow. Opens the full volume chart.
class _WeeklyVolumeCard extends ConsumerWidget {
  const _WeeklyVolumeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(settingsProvider).unit;
    final calculator = StatsCalculator(ref.watch(statsDataProvider), unit);
    final points = calculator.series(
      OverallStat.volume,
      StatPeriod.week,
      DateTime.now(),
    );
    final values = [for (final p in points) p.value ?? 0];
    final peak = values.fold(0.0, math.max);
    final latest = values.isEmpty ? 0.0 : values.last;

    return Material(
      color: AppColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(AppRadii.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/stat/${OverallStat.volume.name}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Volume this week', style: AppText.meta),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    formatCount(latest.round()),
                    style: AppText.numeral(46),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unit.label,
                    style: archivo(size: 15, color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Semantics(
                label: 'Volume for each of the last ${values.length} weeks',
                excludeSemantics: true,
                child: SizedBox(
                  height: 72,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (final (index, value) in values.indexed) ...[
                        if (index > 0) const SizedBox(width: 5),
                        Expanded(
                          child: FractionallySizedBox(
                            heightFactor: peak == 0
                                ? 0.06
                                : math.max(0.06, value / peak),
                            alignment: Alignment.bottomCenter,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: index == values.length - 1
                                    ? AppColors.accent
                                    : AppColors.rail,
                                borderRadius: const BorderRadius.all(
                                  AppRadii.plate,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
