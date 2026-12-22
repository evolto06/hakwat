import '../../data/database.dart';
import '../../data/workout_repository.dart';

/// When each routine was last finished. Takes the log newest first.
Map<String, DateTime> lastDoneByRoutine(List<WorkoutSummary> log) {
  final result = <String, DateTime>{};
  for (final WorkoutSummary(:workout) in log) {
    final routineId = workout.routineId;
    if (routineId == null || workout.finishedAt == null) continue;
    result.putIfAbsent(routineId, () => workout.startedAt);
  }
  return result;
}

/// How far back a routine still counts as part of the current rotation.
const rotationWindow = Duration(days: 21);

/// The routine to offer first: of those done in the last three weeks, the one
/// that
/// has waited longest. With none that recent, the first in the list.
Routine? nextRoutine(
  List<Routine> routines,
  Map<String, DateTime> lastDone,
  DateTime now,
) {
  if (routines.isEmpty) return null;
  final cutoff = now.subtract(rotationWindow);
  Routine? next;
  for (final routine in routines) {
    final done = lastDone[routine.id];
    if (done == null || done.isBefore(cutoff)) continue;
    if (next == null || done.isBefore(lastDone[next.id]!)) next = routine;
  }
  return next ?? routines.first;
}

/// Finished workouts on each day of this week, Monday first, in local time.
List<int> workoutsByWeekday(List<WorkoutSummary> log, DateTime now) {
  final local = now.toLocal();
  final monday = DateTime(
    local.year,
    local.month,
    local.day - (local.weekday - DateTime.monday),
  );
  final nextMonday = DateTime(monday.year, monday.month, monday.day + 7);
  final counts = List.filled(7, 0);
  for (final summary in log) {
    if (summary.isOpen) continue;
    final start = summary.workout.startedAt.toLocal();
    if (start.isBefore(monday) || !start.isBefore(nextMonday)) continue;
    counts[start.weekday - DateTime.monday]++;
  }
  return counts;
}
