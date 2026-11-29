import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../core/format.dart';
import 'seed_exercises.dart';
import 'tables.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Gyms,
    Exercises,
    Routines,
    RoutineExercises,
    Workouts,
    WorkoutExercises,
    WorkoutSets,
    BodyweightEntries,
    Settings,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'hakwat'));

  /// Bump this with every structure change, then run
  /// `dart run drift_dev make-migrations` and fill in the new step.
  @override
  int get schemaVersion => 2;

  /// The first version whose data is kept on upgrade. Anything older came
  /// from feature work, held only mock data, and is rebuilt from scratch.
  static const firstMigratedVersion = 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedLibrary();
    },
    onUpgrade: (m, from, to) async {
      if (from < firstMigratedVersion) {
        for (final entity in allSchemaEntities.toList().reversed) {
          await m.drop(entity);
        }
        await m.createAll();
        await seedLibrary();
        return;
      }
      // Step migrations from version 2 onwards go here, written with the
      // `stepByStep` helper that make-migrations generates in
      // database.steps.dart. Until then no upgrade from 2 exists, so a
      // version change without a step fails loudly instead of silently
      // opening a database whose tables don't match the code.
      throw UnsupportedError(
        'No migration from schema version $from to $to. '
        'Add a step in AppDatabase.migration.',
      );
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> seedLibrary() async {
    await batch((b) {
      b.insertAll(exercises, [
        for (final entry in seedExerciseNames.entries)
          for (final name in entry.value)
            ExercisesCompanion.insert(
              id: exerciseIdFor(name),
              name: name,
              category: entry.key,
              isMachine: Value(seedMachineExercises.contains(name)),
            ),
      ]);
    });
  }

  /// Removes every row, children first. Call inside a transaction when it is
  /// part of a larger replacement.
  Future<void> deleteEverything() async {
    await transaction(() async {
      await delete(workoutSets).go();
      await delete(workoutExercises).go();
      await delete(workouts).go();
      await delete(routineExercises).go();
      await delete(routines).go();
      await delete(bodyweightEntries).go();
      await delete(settings).go();
      await delete(exercises).go();
      await delete(gyms).go();
    });
  }

  /// Puts the app back to how a fresh install looks.
  Future<void> resetToFreshInstall() async {
    await transaction(() async {
      await deleteEverything();
      await seedLibrary();
    });
  }
}
