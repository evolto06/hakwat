import 'package:flutter_test/flutter_test.dart';
import 'package:hakwat/core/format.dart';
import 'package:hakwat/data/database.dart';
import 'package:hakwat/data/workout_repository.dart';
import 'package:hakwat/features/train/training_week.dart';

void main() {
  // A Wednesday.
  final now = DateTime(2026, 12, 23, 18);

  Routine routine(String id) => Routine(id: id, name: id, sortOrder: 0);

  WorkoutSummary workout(
    DateTime start, {
    String? routineId,
    bool open = false,
  }) => WorkoutSummary(
    Workout(
      id: '$start',
      routineId: routineId,
      nameSnapshot: '',
      startedAt: start,
      finishedAt: open ? null : start.add(const Duration(hours: 1)),
    ),
    const [],
  );

  group('nextRoutine', () {
    final routines = [routine('a'), routine('b'), routine('c')];

    test('is the one that has waited longest', () {
      final done = {
        'a': now.subtract(const Duration(days: 2)),
        'b': now.subtract(const Duration(days: 9)),
        'c': now.subtract(const Duration(days: 5)),
      };
      expect(nextRoutine(routines, done, now)?.id, 'b');
    });

    test('ignores routines dropped weeks ago', () {
      final done = {
        'a': now.subtract(const Duration(days: 2)),
        'b': now.subtract(const Duration(days: 25)),
      };
      expect(nextRoutine(routines, done, now)?.id, 'a');
    });

    test('falls back to the first routine, or none', () {
      expect(nextRoutine(routines, const {}, now)?.id, 'a');
      expect(nextRoutine(const [], const {}, now), isNull);
    });
  });

  test('lastDoneByRoutine keeps the newest finished workout', () {
    final log = [
      workout(DateTime(2026, 12, 23), routineId: 'a', open: true),
      workout(DateTime(2026, 12, 20), routineId: 'a'),
      workout(DateTime(2026, 12, 10), routineId: 'a'),
      workout(DateTime(2026, 12, 9)),
    ];
    expect(lastDoneByRoutine(log), {'a': DateTime(2026, 12, 20)});
  });

  test('workoutsByWeekday counts this week only, from Monday', () {
    final log = [
      workout(DateTime(2026, 12, 23, 17), open: true),
      workout(DateTime(2026, 12, 22, 19)),
      workout(DateTime(2026, 12, 22, 7)),
      workout(DateTime(2026, 12, 21)),
      workout(DateTime(2026, 12, 20, 23)),
    ];
    expect(workoutsByWeekday(log, now), [1, 2, 0, 0, 0, 0, 0]);
  });

  test('formatDaysAgo counts calendar days', () {
    expect(formatDaysAgo(DateTime(2026, 12, 23, 1), now), 'today');
    expect(formatDaysAgo(DateTime(2026, 12, 22, 23, 59), now), 'yesterday');
    expect(formatDaysAgo(DateTime(2026, 12, 11), now), '12 days ago');
    expect(formatDaysAgo(DateTime(2026, 10, 3), now), 'Oct 3');
    expect(formatDaysAgo(DateTime(2025, 10, 3), now), 'Oct 3, 2025');
  });
}
