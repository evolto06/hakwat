import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../data/workout_repository.dart';

/// Starts a workout, from a routine if one is given, and opens it. If one is
/// already open, that one opens instead, because only one workout can be open
/// at a time.
Future<void> startWorkout(
  BuildContext context,
  WidgetRef ref, {
  String? routineId,
}) async {
  final repo = ref.read(workoutRepositoryProvider);
  String id;
  try {
    id = routineId == null
        ? await repo.startEmpty()
        : await repo.startFromRoutine(routineId);
  } on WorkoutAlreadyOpen catch (open) {
    id = open.workoutId;
  }
  if (context.mounted) context.push('/workout/$id');
}
