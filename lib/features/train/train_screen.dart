import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../workout/start_workout.dart';
import 'training_week.dart';

/// The home tab: this week, the workout to do now, and every routine.
class TrainScreen extends ConsumerWidget {
  const TrainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final openWorkout = ref.watch(openWorkoutProvider);
    final log = ref.watch(logProvider);
    final routines = ref.watch(routinesProvider);
    // Drawn in one go, so the start card never flashes before a resume card.
    final ready = openWorkout.hasValue && log.hasValue && routines.hasValue;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: listBottomPadding),
          children: [
            TabHeader(
              DateFormat.EEEE().format(now),
              subtitle: DateFormat.MMMMd().format(now),
              actions: [
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  color: AppColors.textSecondary,
                  tooltip: 'Settings',
                  onPressed: () => context.push('/settings'),
                ),
              ],
            ),
            if (ready) ...[
              _WeekBar(
                counts: workoutsByWeekday(log.requireValue, now),
                today: now.weekday - DateTime.monday,
              ),
              const SizedBox(height: 20),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: openWorkout.value == null
                    ? _StartCard(routines: routines.requireValue, now: now)
                    : _ResumeCard(workout: openWorkout.value!),
              ),
              SectionHeader(
                'Routines',
                action: TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('New routine'),
                  onPressed: () => context.push('/routine-editor'),
                ),
              ),
              const SizedBox(height: 4),
              if (routines.requireValue.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Text(
                    'Save the exercises you repeat as a routine, then start '
                    'it from here with one tap.',
                    style: archivo(
                      size: 15,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Column(
                  children: [
                    for (final (index, routine)
                        in routines.requireValue.indexed)
                      _RoutineTile(
                        index: index,
                        count: routines.requireValue.length,
                        routine: routine,
                        canStart: openWorkout.value == null,
                        now: now,
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The week as a loaded bar: a full plate for each day trained, a yellow one
/// for today until it's done, and a small collar for the rest.
class _WeekBar extends StatelessWidget {
  const _WeekBar({required this.counts, required this.today});
  final List<int> counts;
  final int today;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final total = counts.fold(0, (sum, n) => sum + n);
    final label = '$total ${total == 1 ? 'workout' : 'workouts'} this week';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Column(
              children: [
                SizedBox(
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.rail,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      Row(
                        children: [
                          for (final (day, count) in counts.indexed)
                            Expanded(child: Center(child: _plate(day, count))),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final (day, letter) in _letters.indexed)
                      Expanded(
                        child: Text(
                          letter,
                          textAlign: TextAlign.center,
                          style: archivo(
                            size: 13,
                            weight: day == today ? 750 : 400,
                            color: day == today
                                ? AppColors.textPrimary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(label, style: AppText.meta),
        ],
      ),
    );
  }

  Widget _plate(int day, int count) {
    final trained = count > 0;
    final full = trained || day == today;
    return Container(
      width: full ? 14 : 8,
      height: full ? 44 : 16,
      decoration: BoxDecoration(
        color: trained
            ? AppColors.done
            : day == today
            ? AppColors.accent
            : AppColors.outline,
        borderRadius: const BorderRadius.all(AppRadii.plate),
      ),
    );
  }
}

/// The card holding the one thing to do next.
class _MainCard extends StatelessWidget {
  const _MainCard({required this.children, this.active = false});
  final List<Widget> children;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: const BorderRadius.all(AppRadii.card),
        border: active ? Border.all(color: AppColors.accent, width: 2) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _StartCard extends ConsumerWidget {
  const _StartCard({required this.routines, required this.now});
  final List<Routine> routines;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lastDone = ref.watch(routinesLastDoneProvider);
    final next = nextRoutine(routines, lastDone, now);
    if (next == null) {
      return _MainCard(
        children: [
          Text('Ready when you are', style: AppText.title),
          const SizedBox(height: 4),
          Text(
            'Start empty and add exercises as you go.',
            style: archivo(size: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          FilledButton(
            style: primaryButtonStyle,
            onPressed: () => startWorkout(context, ref),
            child: const Text('Start workout'),
          ),
        ],
      );
    }

    final exercises =
        ref.watch(routineDetailProvider(next.id)).value?.exercises ?? const [];
    final done = lastDone[next.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MainCard(
          children: [
            Text('Up next', style: AppText.meta),
            const SizedBox(height: 2),
            Text(next.name, style: AppText.title),
            const SizedBox(height: 3),
            Text(
              done == null
                  ? 'Not done yet'
                  : 'Last done ${formatDaysAgo(done, now)}',
              style: AppText.meta,
            ),
            const SizedBox(height: 14),
            ExerciseLines(
              lines: [
                for (final item in exercises)
                  (item.row.targetSets, item.exercise.name),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: primaryButtonStyle,
              onPressed: () => startWorkout(context, ref, routineId: next.id),
              child: const Text('Start workout'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.textPrimary,
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: () => startWorkout(context, ref),
          child: const Text('Start an empty workout'),
        ),
      ],
    );
  }
}

class _ResumeCard extends ConsumerWidget {
  const _ResumeCard({required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(workoutDetailProvider(workout.id)).value;
    final done = detail?.completedSets ?? 0;
    final total = done + (detail?.incompleteSets ?? 0);
    return _MainCard(
      active: true,
      children: [
        Text(
          'In progress',
          style: archivo(size: 13, weight: 650, color: AppColors.accent),
        ),
        const SizedBox(height: 2),
        Text(workout.nameSnapshot, style: AppText.title),
        const SizedBox(height: 10),
        ElapsedClock(start: workout.startedAt, style: AppText.numeral(56)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: PlateRail(total: total, done: done, decorative: true),
            ),
            const SizedBox(width: 12),
            Text(
              '$done of $total ${total == 1 ? 'set' : 'sets'}',
              style: AppText.meta,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton(
          style: primaryButtonStyle,
          onPressed: () => context.push('/workout/${workout.id}'),
          child: const Text('Resume workout'),
        ),
      ],
    );
  }
}

class _RoutineTile extends ConsumerWidget {
  const _RoutineTile({
    required this.index,
    required this.count,
    required this.routine,
    required this.canStart,
    required this.now,
  });
  final int index;
  final int count;
  final Routine routine;
  final bool canStart;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final size = ref.watch(routineSizesProvider).value?[routine.id] ?? 0;
    final done = ref.watch(routinesLastDoneProvider)[routine.id];
    return GroupedTile(
      index: index,
      count: count,
      title: Text(routine.name),
      subtitle: Text(
        [
          '$size ${size == 1 ? 'exercise' : 'exercises'}',
          if (done != null) 'last done ${formatDaysAgo(done, now)}',
        ].join(', '),
      ),
      trailing: canStart
          ? IconButton(
              icon: const Icon(Icons.play_arrow_rounded),
              tooltip: 'Start ${routine.name}',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.field,
                foregroundColor: AppColors.textPrimary,
                minimumSize: const Size(48, 48),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(AppRadii.control),
                ),
              ),
              onPressed: () =>
                  startWorkout(context, ref, routineId: routine.id),
            )
          : const Padding(
              padding: EdgeInsets.only(right: 8),
              child: Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ),
      onTap: () => context.push('/routine/${routine.id}'),
    );
  }
}
