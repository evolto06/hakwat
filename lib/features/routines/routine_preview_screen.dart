import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../workout/start_workout.dart';

class RoutinePreviewScreen extends ConsumerWidget {
  const RoutinePreviewScreen({super.key, required this.routineId});
  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routineDetailProvider(routineId)).value;
    final openWorkout = ref.watch(openWorkoutProvider).value;
    final exercises = detail?.exercises ?? const [];
    final gymNames = ref.watch(gymNamesProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(detail?.routine.name ?? ''),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => context.push('/routine-editor?id=$routineId'),
          ),
          if (detail != null) _Menu(routine: detail.routine),
        ],
      ),
      body: exercises.isEmpty
          ? const EmptyState(
              icon: Icons.layers_outlined,
              title: 'No exercises',
              message: 'Edit this routine to add exercises.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: exercises.length,
              itemBuilder: (context, index) {
                final item = exercises[index];
                final sets = item.row.targetSets;
                return GroupedTile(
                  index: index,
                  count: exercises.length,
                  title: Text(
                    exerciseLabel(
                      item.exercise.name,
                      gymNames[item.exercise.gymId],
                    ),
                  ),
                  subtitle: Text(item.exercise.category),
                  trailing: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('$sets', style: AppText.numeral(22)),
                        const SizedBox(width: 4),
                        Text(sets == 1 ? 'set' : 'sets', style: AppText.meta),
                      ],
                    ),
                  ),
                );
              },
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          child: FilledButton(
            style: primaryButtonStyle,
            onPressed: detail == null
                ? null
                : openWorkout == null
                ? () => startWorkout(context, ref, routineId: routineId)
                : () => context.push('/workout/${openWorkout.id}'),
            child: Text(
              openWorkout == null ? 'Start workout' : 'Resume open workout',
            ),
          ),
        ),
      ),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.routine});
  final Routine routine;

  Future<void> _duplicate(BuildContext context, WidgetRef ref) async {
    final id = await ref.read(routineRepositoryProvider).duplicate(routine.id);
    if (context.mounted) context.pushReplacement('/routine/$id');
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await confirm(
      context,
      title: 'Delete ${routine.name}?',
      message: 'Past workouts from this routine stay in your history.',
      action: 'Delete',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    final repo = ref.read(routineRepositoryProvider);
    context.pop();
    await repo.delete(routine.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<void>(
      tooltip: 'Routine options',
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => _duplicate(context, ref),
          child: const Text('Duplicate'),
        ),
        PopupMenuItem(
          onTap: () => _delete(context, ref),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}
