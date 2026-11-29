import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/widgets.dart';
import '../../data/workout_repository.dart';

/// Starts a workout from a routine and opens it. If one is already open, that
/// one opens instead, because only one workout can be open at a time.
Future<void> startRoutineWorkout(
  BuildContext context,
  WidgetRef ref,
  String routineId,
) => _startAndOpen(
  context,
  () => ref.read(workoutRepositoryProvider).startFromRoutine(routineId),
);

Future<void> _startAndOpen(
  BuildContext context,
  Future<String> Function() start,
) async {
  String id;
  try {
    id = await start();
  } on WorkoutAlreadyOpen catch (open) {
    id = open.workoutId;
  }
  if (context.mounted) context.push('/workout/$id');
}

/// A full-width bar above the tabs. It reads "Start workout" when nothing is
/// open, and "Resume workout" with the running clock otherwise.
class WorkoutButton extends ConsumerWidget {
  const WorkoutButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openWorkoutProvider);
    final workout = open.value;
    final label = archivo(size: 16, weight: 700, color: AppColors.onAccent);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: Material(
          color: AppColors.accent,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(AppRadii.card),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              if (workout != null) {
                context.push('/workout/${workout.id}');
              } else {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  useRootNavigator: true,
                  showDragHandle: true,
                  builder: (_) => const _StartSheet(),
                );
              }
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      workout == null ? 'Start workout' : 'Resume workout',
                      style: label,
                    ),
                  ),
                  if (workout == null)
                    const Icon(
                      Icons.keyboard_arrow_up_rounded,
                      color: AppColors.onAccent,
                    )
                  else
                    ElapsedClock(
                      start: workout.startedAt,
                      style: AppText.numeral(26, color: AppColors.onAccent),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StartSheet extends ConsumerWidget {
  const _StartSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider).value ?? const [];
    final rootContext = GoRouter.of(context).routerDelegate.navigatorKey.currentContext!;

    void start(Future<String> Function() action) {
      Navigator.pop(context);
      _startAndOpen(rootContext, action);
    }

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
      ),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Start workout',
              style: AppText.display.copyWith(fontSize: 34),
            ),
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: const Icon(Icons.add_rounded, color: AppColors.accent),
            title: const Text('Empty workout'),
            onTap: () =>
                start(ref.read(workoutRepositoryProvider).startEmpty),
          ),
          if (routines.isNotEmpty)
            const SectionHeader('From a routine'),
          for (final routine in routines)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 20),
              title: Text(routine.name),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => start(
                () => ref
                    .read(workoutRepositoryProvider)
                    .startFromRoutine(routine.id),
              ),
            ),
        ],
      ),
    );
  }
}
