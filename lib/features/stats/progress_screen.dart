import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../../data/seed_exercises.dart';
import '../../data/stats.dart';
import 'bodyweight_screen.dart';

class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unit = ref.watch(settingsProvider).unit;
    final stats = StatsCalculator(ref.watch(statsDataProvider), unit);
    final setsByGroup = [
      for (final category in categories)
        (category, stats.category(category).setCount),
    ]..sort((a, b) => b.$2.compareTo(a.$2));
    final mostSets = setsByGroup.first.$2;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: listBottomPadding),
          children: [
            const TabHeader('Progress'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  _WeeklyVolumeCard(stats: stats),
                  const SizedBox(height: 10),
                  _BodyweightCard(entries: stats.data.bodyweight, unit: unit),
                ],
              ),
            ),
            const SectionHeader('All time'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: _FigureGrid(stats: stats),
            ),
            const SectionHeader('By muscle group'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                children: [
                  for (final (index, (category, sets)) in setsByGroup.indexed)
                    GroupedTile(
                      index: index,
                      count: setsByGroup.length,
                      title: Text(category),
                      subtitle: _ShareBar(
                        share: mostSets == 0 ? 0 : sets / mostSets,
                      ),
                      trailing: Padding(
                        padding: const EdgeInsets.only(left: 16, right: 8),
                        child: Text(
                          '${formatCount(sets)} ${sets == 1 ? 'set' : 'sets'}',
                          style: AppText.numeral(20),
                        ),
                      ),
                      onTap: () => context.push('/category/$category'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How a muscle group's sets compare with the most trained one.
class _ShareBar extends StatelessWidget {
  const _ShareBar({required this.share});
  final double share;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(AppRadii.plate),
        child: Container(
          height: 6,
          color: AppColors.field,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(
            widthFactor: share,
            heightFactor: 1,
            child: const ColoredBox(color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// The all-time figures, two to a row. Each opens its chart.
class _FigureGrid extends StatelessWidget {
  const _FigureGrid({required this.stats});
  final StatsCalculator stats;

  @override
  Widget build(BuildContext context) {
    final workouts = stats.totalWorkouts;
    final minutes = workouts == 0
        ? 0
        : stats.totalDuration.inMinutes ~/ workouts;
    final figures = [
      (OverallStat.workouts, 'Workouts', formatCount(workouts), null),
      (OverallStat.duration, 'Average duration', '$minutes', 'min'),
      (
        OverallStat.volume,
        'Volume',
        formatCount(stats.unitVolume(stats.totalVolumeKg).round()),
        stats.unit.label,
      ),
      (OverallStat.sets, 'Total sets', formatCount(stats.totalSets), null),
      (OverallStat.reps, 'Total reps', formatCount(stats.totalReps), null),
      (
        OverallStat.repsPerSet,
        'Reps per set',
        formatNumber(stats.repsPerSet),
        null,
      ),
    ];
    return Column(
      children: [
        for (var row = 0; row < figures.length; row += 2)
          Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 10),
            child: Row(
              children: [
                for (final (column, (stat, label, value, suffix))
                    in figures.skip(row).take(2).indexed) ...[
                  if (column > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _Tappable(
                      onTap: () => context.push('/stat/${stat.name}'),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: AppText.meta),
                            const SizedBox(height: 4),
                            _Figure(value: value, unit: suffix, size: 36),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// A big number with its unit beside it, shrunk to fit if it has to be.
class _Figure extends StatelessWidget {
  const _Figure({required this.value, required this.size, this.unit});
  final String value;
  final String? unit;
  final double size;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(value, style: AppText.numeral(size)),
          if (unit != null) ...[
            const SizedBox(width: 5),
            Text(
              unit!,
              style: archivo(size: 15, color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tappable extends StatelessWidget {
  const _Tappable({required this.onTap, required this.child});
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: const BorderRadius.all(AppRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: child),
    );
  }
}

/// The latest bodyweight, with a button to log today's.
class _BodyweightCard extends StatelessWidget {
  const _BodyweightCard({required this.entries, required this.unit});
  final List<BodyweightEntry> entries;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    // Day keys sort as text, so the greatest is the newest.
    final latest = entries.isEmpty
        ? null
        : entries.reduce((a, b) => a.date.compareTo(b.date) >= 0 ? a : b);
    return _Tappable(
      onTap: () => context.push('/bodyweight'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    latest == null
                        ? 'Bodyweight'
                        : 'Bodyweight, '
                              '${formatDaysAgo(parseDayKey(latest.date), DateTime.now())}',
                    style: AppText.meta,
                  ),
                  const SizedBox(height: 4),
                  if (latest == null)
                    Text(
                      'Not logged yet',
                      style: archivo(size: 16, weight: 600),
                    )
                  else
                    _Figure(
                      value: formatWeight(latest.weightKg, unit),
                      unit: unit.label,
                      size: 36,
                    ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.field,
                foregroundColor: AppColors.textPrimary,
              ),
              onPressed: () => showBodyweightEntry(context),
              child: const Text('Log weight'),
            ),
          ],
        ),
      ),
    );
  }
}

/// This week's volume over a strip of the last twelve weeks, the newest in
/// plate yellow. Opens the full volume chart.
class _WeeklyVolumeCard extends StatelessWidget {
  const _WeeklyVolumeCard({required this.stats});
  final StatsCalculator stats;

  @override
  Widget build(BuildContext context) {
    final points = stats.series(
      OverallStat.volume,
      StatPeriod.week,
      DateTime.now(),
    );
    final values = [for (final p in points) p.value ?? 0];
    final peak = values.fold(0.0, math.max);
    final latest = values.isEmpty ? 0.0 : values.last;

    return _Tappable(
      onTap: () => context.push('/stat/${OverallStat.volume.name}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Volume this week', style: AppText.meta)),
                Text('Last ${values.length} weeks', style: AppText.meta),
              ],
            ),
            const SizedBox(height: 4),
            _Figure(
              value: formatCount(latest.round()),
              unit: stats.unit.label,
              size: 48,
            ),
            const SizedBox(height: 14),
            Semantics(
              label: 'Volume for each of the last ${values.length} weeks',
              excludeSemantics: true,
              child: SizedBox(
                height: 88,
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
    );
  }
}
