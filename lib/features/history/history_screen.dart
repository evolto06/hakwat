import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/workout_repository.dart';

class _Month {
  _Month(this.first);
  final DateTime first;
  final List<WorkoutSummary> workouts = [];
}

List<_Month> _groupByMonth(List<WorkoutSummary> workouts) {
  final months = <_Month>[];
  for (final summary in workouts) {
    final local = summary.workout.startedAt.toLocal();
    if (months.isEmpty ||
        months.last.first.year != local.year ||
        months.last.first.month != local.month) {
      months.add(_Month(DateTime(local.year, local.month)));
    }
    months.last.workouts.add(summary);
  }
  return months;
}

/// Every workout, newest first. Each month's name stays at the top while its
/// workouts scroll past, so it doubles as the screen's title.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = ref.watch(logProvider);
    final months = _groupByMonth(log.value ?? const []);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (log) {
          AsyncValue(hasValue: false, hasError: false) =>
            const SizedBox.shrink(),
          AsyncError(:final error) => Center(child: Text('$error')),
          _ when months.isEmpty => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const TabHeader('History'),
              Expanded(
                child: EmptyState(
                  icon: Icons.calendar_today_rounded,
                  title: 'No workouts yet',
                  message: 'Finished workouts are kept here, month by month.',
                  action: FilledButton(
                    onPressed: () => context.go('/train'),
                    child: const Text('Go to Train'),
                  ),
                ),
              ),
            ],
          ),
          _ => CustomScrollView(
            slivers: [
              for (final month in months)
                SliverMainAxisGroup(
                  slivers: [
                    PinnedHeaderSliver(child: _MonthHeader(month: month)),
                    SliverList.builder(
                      itemCount: month.workouts.length,
                      itemBuilder: (context, index) =>
                          _WorkoutCard(summary: month.workouts[index]),
                    ),
                  ],
                ),
              const SliverPadding(
                padding: EdgeInsets.only(bottom: listBottomPadding),
              ),
            ],
          ),
        },
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({required this.month});
  final _Month month;

  @override
  Widget build(BuildContext context) {
    final count = month.workouts.length;
    final workouts = '$count ${count == 1 ? 'workout' : 'workouts'}';
    final thisYear = month.first.year == DateTime.now().year;
    return ColoredBox(
      color: AppColors.background,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  DateFormat.MMMM().format(month.first),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: AppText.display,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              thisYear ? workouts : '${month.first.year}, $workouts',
              style: archivo(size: 14, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.summary});
  final WorkoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final workout = summary.workout;
    final date = workout.startedAt.toLocal();
    final duration = summary.duration;
    final sets = summary.lines.fold(0, (sum, line) => sum + line.completedSets);
    final open = summary.isOpen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(AppRadii.card),
          side: open
              ? const BorderSide(color: AppColors.accent, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            open ? '/workout/${workout.id}' : '/history/${workout.id}',
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 46, child: _DateRail(date: date)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(workout.nameSnapshot, style: AppText.cardTitle),
                      const SizedBox(height: 3),
                      if (open)
                        Text(
                          'In progress',
                          style: archivo(
                            size: 13,
                            weight: 650,
                            color: AppColors.accent,
                          ),
                        )
                      else
                        Text(
                          [
                            if (duration != null) formatDuration(duration),
                            '$sets ${sets == 1 ? 'set' : 'sets'}',
                          ].join(', '),
                          style: AppText.meta,
                        ),
                      const SizedBox(height: 8),
                      if (summary.lines.isEmpty)
                        Text(
                          'No sets completed yet',
                          style: archivo(size: 14, color: AppColors.textBody),
                        )
                      else
                        ExerciseLines(
                          lines: [
                            for (final line in summary.lines)
                              (line.completedSets, line.exerciseName),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DateRail extends StatelessWidget {
  const _DateRail({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('${date.day}', style: AppText.numeral(40)),
        const SizedBox(height: 2),
        Text(DateFormat.E().format(date), style: AppText.meta),
      ],
    );
  }
}
