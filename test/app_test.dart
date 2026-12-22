import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hakwat/app/providers.dart';
import 'package:hakwat/core/widgets.dart';
import 'package:hakwat/data/backup.dart';
import 'package:hakwat/data/database.dart';
import 'package:hakwat/data/library_repositories.dart';
import 'package:hakwat/data/seed_exercises.dart';
import 'package:hakwat/data/workout_repository.dart';
import 'package:hakwat/main.dart';
import 'package:hakwat/services/rest_alerts.dart';

class FakeRestAlerts extends RestAlerts {
  final scheduled = <DateTime>[];
  int cancels = 0;

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> schedule(DateTime at) async => scheduled.add(at);

  @override
  Future<void> cancel() async => cancels++;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final mock = File('assets/dev/mock_data.json').readAsStringSync();

  late AppDatabase db;
  late FakeRestAlerts alerts;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    alerts = FakeRestAlerts();
  });

  Future<void> pumpApp(WidgetTester tester, {bool loadMock = true}) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (loadMock) {
      await tester.runAsync(() => replaceAllData(db, parseBackup(mock)));
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) => db),
          restAlertsProvider.overrideWith((ref) => alerts),
        ],
        child: const HakwatApp(),
      ),
    );
    await settle(tester);
  }

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await settle(tester);
  }

  testWidgets('empty states on a fresh install', (tester) async {
    await pumpApp(tester, loadMock: false);
    expect(find.text('0 workouts this week'), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);
    expect(find.text('New routine'), findsOneWidget);

    await openTab(tester, 'History');
    expect(find.text('No workouts yet'), findsOneWidget);
    await tester.tap(find.text('Go to Train'));
    await settle(tester);

    await tester.tap(find.text('Start workout'));
    await settle(tester);
    expect(find.text('Add exercise'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('the bottom bar is the only navigation', (tester) async {
    await pumpApp(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
    expect(find.byType(Drawer), findsNothing);
    expect(find.byTooltip('Menu'), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);
    await closeApp(tester, db);
  });

  testWidgets('back goes to Train before leaving the app', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Progress');
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      2,
    );
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    await closeApp(tester, db);
  });

  testWidgets('an open workout can be resumed from every tab', (tester) async {
    await pumpApp(tester);
    for (final tab in ['Train', 'History', 'Progress', 'Exercises']) {
      await openTab(tester, tab);
      expect(find.text('Resume workout'), findsOneWidget, reason: tab);
    }
    await tester.tap(find.text('Resume workout'));
    await settle(tester);
    expect(find.text('Finish'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('History lists workouts under their month', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'History');
    expect(find.text('October'), findsOneWidget);
    expect(find.textContaining('8 workouts'), findsOneWidget);
    expect(find.text('Tonys Upper Minimalist'), findsOneWidget);
    expect(find.text('In progress'), findsOneWidget);
    expect(logLine(2, 'Tony Machine Fly'), findsWidgets);
    expect(find.textContaining('107 min'), findsOneWidget);
    expect(find.text('Fri'), findsWidgets);
    expect(find.text('30'), findsWidgets);
    await closeApp(tester, db);
  });

  testWidgets('the month in view stays at the top', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'History');
    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('September'),
      300,
      scrollable: list,
    );
    await tester.drag(list, const Offset(0, -900));
    await settle(tester);
    expect(find.text('October'), findsNothing);
    expect(tester.getTopLeft(find.text('September')).dy, lessThan(40));
    await closeApp(tester, db);
  });

  testWidgets('Train lists routines in their own order', (tester) async {
    await pumpApp(tester);
    final titles = [
      'Gladiator Upper',
      'Tonys Upper SARMS Focus',
      'Tonys Legs B',
      'Tonys Upper A',
      'Tonys Upper B',
      'Tonys Legs',
      'Tony Chest',
      'Tonys Back',
      'Full Body',
    ];
    await tester.scrollUntilVisible(
      find.text(titles.last),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    double? lastY;
    for (final title in titles) {
      final y = tester.getTopLeft(find.text(title, skipOffstage: false)).dy;
      if (lastY != null) expect(y, greaterThan(lastY));
      lastY = y;
    }
    await closeApp(tester, db);
  });

  testWidgets('a routine starts from its row in one tap', (tester) async {
    await tester.runAsync(() async {
      await replaceAllData(db, parseBackup(mock));
      final open = await WorkoutRepository(db).watchOpen().first;
      await WorkoutRepository(db).delete(open!.id);
    });
    await pumpApp(tester, loadMock: false);
    expect(find.text('Up next'), findsOneWidget);
    expect(find.text('Start an empty workout'), findsOneWidget);

    final start = find.byTooltip('Start Tonys Legs B');
    await tester.scrollUntilVisible(
      start,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(start);
    await settle(tester);
    expect(find.text('Finish'), findsOneWidget);
    expect(find.text('Tonys Legs B'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('a routine can be deleted from its page', (tester) async {
    await pumpApp(tester);
    final row = find.text('Gladiator Upper');
    await tester.scrollUntilVisible(
      row,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(row);
    await settle(tester);
    expect(find.text('Resume open workout'), findsOneWidget);

    await tester.tap(find.byTooltip('Routine options'));
    await settle(tester);
    await tester.tap(find.text('Delete'));
    await settle(tester);
    expect(find.text('Delete Gladiator Upper?'), findsOneWidget);
    await tester.tap(find.text('Delete').last);
    await settle(tester);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 900));
    await settle(tester);
    expect(find.text('Tonys Upper SARMS Focus'), findsOneWidget);
    expect(find.text('Gladiator Upper'), findsNothing);
    await closeApp(tester, db);
  });

  testWidgets('Progress shows figures that open their charts', (tester) async {
    await pumpApp(tester);
    await openTab(tester, 'Progress');
    expect(find.text('Volume this week'), findsOneWidget);
    expect(find.text('Log weight'), findsOneWidget);
    expect(find.text('Workouts'), findsOneWidget);
    expect(find.text('Reps per set'), findsOneWidget);

    await tester.tap(find.text('Volume'));
    await settle(tester);
    expect(find.text('kg lifted per month'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('bodyweight can be logged from Progress', (tester) async {
    await pumpApp(tester, loadMock: false);
    await openTab(tester, 'Progress');
    expect(find.text('Not logged yet'), findsOneWidget);
    await tester.tap(find.text('Log weight'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).last, '81.5');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(find.text('81.5'), findsOneWidget);
    expect(find.text('Bodyweight, today'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('an open workout shows one exercise at a time', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Resume workout'));
    await settle(tester);
    // Only the Lat Raise still has a set to do, so only it is open.
    expect(find.text('Add set'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Add set')).dy,
      lessThan(780),
      reason: 'the screen opens scrolled to the current exercise',
    );

    final first = find.text('Tony Machine Fly');
    await tester.ensureVisible(first);
    await settle(tester);
    await tester.tap(first);
    await settle(tester);
    expect(find.text('Add set', skipOffstage: false), findsNWidgets(2));
    await tester.ensureVisible(first);
    await settle(tester);
    await tester.tap(first);
    await settle(tester);
    expect(find.text('Add set', skipOffstage: false), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('every tab fits a small phone with large text', (tester) async {
    await pumpApp(tester);
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // An overflow is reported as an exception, which fails the test.
    for (final tab in ['Train', 'History', 'Progress', 'Exercises']) {
      await openTab(tester, tab);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester);
    }
    await tester.tap(find.text('Resume workout'));
    await settle(tester);
    await closeApp(tester, db);
  });

  testWidgets('logging a set saves it, starts the rest timer and finishes', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Resume workout'));
    await settle(tester);

    expect(find.text('Tonys Upper Minimalist'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tonys Cable Lat Raise'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);

    // The last row of the Lat Raise card is the one incomplete set in the file.
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(fields.evaluate().length - 2), '12.5');
    await tester.enterText(fields.last, '11');
    await settle(tester);

    final saved = await tester.runAsync(
      () => (db.select(
        db.workoutSets,
      )..where((s) => s.completedAt.isNull())).getSingle(),
    );
    expect(saved!.weightKg, 12.5, reason: 'saved before the set is ticked');
    expect(saved.reps, 11);

    await tester.tap(find.byTooltip('Mark set 2 done').last);
    await settle(tester);
    expect(alerts.scheduled, hasLength(1));
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await settle(tester);
    expect(find.text('Skip'), findsNothing);
    expect(alerts.cancels, greaterThan(0));

    await tester.tap(find.text('Finish'));
    await settle(tester);
    await tester.tap(find.text('Finish').last);
    await settle(tester);

    expect(find.text('Start workout'), findsOneWidget);
    await openTab(tester, 'History');
    expect(find.text('In progress'), findsNothing);
    await tester.tap(find.text('Tonys Upper Minimalist'));
    await settle(tester);
    expect(find.text('12.5 kg × 11'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('switching units updates what the screens show', (tester) async {
    await tester.runAsync(() async {
      await replaceAllData(db, parseBackup(mock));
      await SettingsRepository(db).set(AppSettings.unitKey, 'lb');
    });
    await pumpApp(tester, loadMock: false);
    await tester.tap(find.text('Progress'));
    await settle(tester);
    await tester.tap(find.text('Volume'));
    await settle(tester);
    expect(find.text('lb lifted per month'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('each exercise logs in its own unit, or by pin', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Resume workout'));
    await settle(tester);

    Finder inCard(String title, Finder finder) => find.descendant(
      of: find
          .ancestor(of: find.text(title), matching: find.byType(Material))
          .first,
      matching: finder,
    );

    const pulldown = 'Tonys Single Arm Lat Pulldown';
    await tester.scrollUntilVisible(
      find.text(pulldown),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.text(pulldown));
    await settle(tester);
    expect(inCard(pulldown, find.text('lb')), findsOneWidget);

    const pushdown = 'Tonys Straight Bar Pushdown';
    await tester.scrollUntilVisible(
      find.text(pushdown),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.text(pushdown));
    await settle(tester);
    await tester.ensureVisible(find.text(pushdown));
    await settle(tester);
    expect(inCard(pushdown, find.text('Pin')), findsOneWidget);
    expect(inCard(pushdown, find.textContaining('Pin 8 ×')), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('completing a pin set saves the pin and shows it in history', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.text('Resume workout'));
    await settle(tester);

    const pushdown = 'Tonys Straight Bar Pushdown';
    await tester.scrollUntilVisible(
      find.text(pushdown),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(find.text(pushdown));
    await settle(tester);

    final card = find
        .ancestor(of: find.text(pushdown), matching: find.byType(Material))
        .first;
    final addSet = find.descendant(of: card, matching: find.text('Add set'));
    await tester.ensureVisible(addSet);
    await settle(tester);
    await tester.tap(addSet);
    await settle(tester);
    final fields = find.descendant(of: card, matching: find.byType(TextField));
    await tester.enterText(fields.at(fields.evaluate().length - 2), '11');
    await tester.enterText(fields.last, '9');
    await settle(tester);
    await tester.tap(
      find.descendant(of: card, matching: find.byTooltip('Mark set 2 done')),
    );
    await settle(tester);

    final saved = await tester.runAsync(
      () => (db.select(db.workoutSets)..where((s) => s.pin.equals(11))).get(),
    );
    expect(saved!.single.reps, 9);
    expect(saved.single.weightKg, isNull);
    await closeApp(tester, db);
  });

  testWidgets('volume warns that pin sets are estimated', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.text('Progress'));
    await settle(tester);
    await tester.tap(find.text('Volume'));
    await settle(tester);
    expect(find.textContaining('estimated at 10 lb per pin'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('no pin sets means no estimate warning', (tester) async {
    await tester.runAsync(() async {
      final repo = WorkoutRepository(db);
      final id = await repo.startEmpty();
      await repo.addExercises(id, [exerciseIdFor('Bench Press')]);
      final detail = await repo.watchDetail(id).first;
      await repo.completeSet(
        detail!.exercises.single.sets.single.id,
        weightKg: 60,
        reps: 5,
        at: DateTime.now(),
      );
      await repo.finish(id);
    });
    await pumpApp(tester, loadMock: false);
    await tester.tap(find.text('Progress'));
    await settle(tester);
    await tester.tap(find.text('Volume'));
    await settle(tester);
    expect(find.textContaining('per pin'), findsNothing);
    await closeApp(tester, db);
  });

  testWidgets('a generic machine can be added to a gym from the library', (
    tester,
  ) async {
    await pumpApp(tester);
    await openTab(tester, 'Exercises');

    final generic = find.byWidgetPredicate(
      (w) =>
          w is GroupedTile &&
          (w.title as Text).data == 'Chest Fly' &&
          (w.subtitle as Text?)?.data == 'Machine',
    );
    await tester.scrollUntilVisible(
      generic,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(
      find.descendant(
        of: generic,
        matching: find.byTooltip('Exercise options'),
      ),
    );
    await settle(tester);
    await tester.tap(find.text('Add to a gym'));
    await settle(tester);
    expect(find.text('Generic (no gym)'), findsOneWidget);

    await tester.tap(find.text('Generic (no gym)'));
    await settle(tester);
    await tester.tap(find.text('Gladiator Fitness').last);
    await settle(tester);
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(
      find.text('This gym already has an exercise with this name'),
      findsOneWidget,
      reason: 'the mock data already has a Chest Fly at Gladiator Fitness',
    );
    await closeApp(tester, db);
  });

  testWidgets('exercises can be searched and filtered', (tester) async {
    await pumpApp(tester, loadMock: false);
    await openTab(tester, 'Exercises');
    await tester.enterText(find.byType(TextField), 'curl');
    await settle(tester);
    expect(find.text('Hammer Curl'), findsOneWidget);
    expect(find.text('Bench Press'), findsNothing);

    final chest = find.widgetWithText(FilterChip, 'Chest');
    await tester.ensureVisible(chest);
    await settle(tester);
    await tester.tap(chest);
    await settle(tester);
    expect(find.text('No matches'), findsOneWidget);
    await closeApp(tester, db);
  });

  testWidgets('settings holds data and dev tools', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.scrollUntilVisible(
      find.text('Restore'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Export'), findsOneWidget);

    final clear = find.text('Clear all data');
    await tester.scrollUntilVisible(
      clear,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await settle(tester);
    await tester.tap(clear);
    await settle(tester);
    await tester.tap(find.byTooltip('Back'));
    await settle(tester);
    expect(find.text('0 workouts this week'), findsOneWidget);
    await closeApp(tester, db);
  });
}

/// A line on a log card: the completed set count beside the exercise name.
Finder logLine(int sets, String exercise) => find.ancestor(
  of: find.text(exercise),
  matching: find.byWidgetPredicate(
    (w) =>
        w is Row &&
        w.children.length == 2 &&
        w.children.first is SizedBox &&
        ((w.children.first as SizedBox).child as Text?)?.data == '$sets',
  ),
);

/// Lets database work on real timers finish, then runs the resulting frames.
/// The workout clock ticks forever, so `pumpAndSettle` would never return.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pump(const Duration(milliseconds: 400));
}

/// Tears the app down inside the test so the database's own cleanup timers
/// finish before the test framework checks for pending ones.
Future<void> closeApp(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await settle(tester);
  await tester.runAsync(db.close);
  await tester.pump(const Duration(seconds: 1));
}
