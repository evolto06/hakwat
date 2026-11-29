import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../workout/workout_button.dart';

class RoutinePreviewScreen extends ConsumerWidget {
  const RoutinePreviewScreen({super.key, required this.routineId});
  final String routineId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routineDetailProvider(routineId)).value;
    final hasOpenWorkout = ref.watch(openWorkoutProvider).value != null;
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
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(56),
              textStyle: archivo(size: 16, weight: 700),
              disabledBackgroundColor: AppColors.card,
              disabledForegroundColor: AppColors.textSecondary,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(AppRadii.card),
              ),
            ),
            onPressed: hasOpenWorkout || detail == null
                ? null
                : () => startRoutineWorkout(context, ref, routineId),
            child: Text(
              hasOpenWorkout
                  ? 'Finish your open workout first'
                  : 'Start workout',
            ),
          ),
        ),
      ),
    );
  }
}
