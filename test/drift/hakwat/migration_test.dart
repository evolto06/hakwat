// Schema checks against the dumps in drift_schemas/hakwat/. After bumping
// AppDatabase.schemaVersion, `dart run drift_dev make-migrations` adds a dump
// for the new version and a generated test for each upgrade step.
import 'package:drift/drift.dart';
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hakwat/data/database.dart';

import 'generated/schema.dart';
import 'generated/schema_v2.dart' as v2;

class _UnmigratedNextVersion extends AppDatabase {
  _UnmigratedNextVersion(super.executor);

  @override
  int get schemaVersion => super.schemaVersion + 1;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late SchemaVerifier verifier;

  setUpAll(() {
    verifier = SchemaVerifier(GeneratedHelper());
  });

  test('the current schema has a dump and matches it', () async {
    final latest = GeneratedHelper.versions.last;
    final schema = await verifier.schemaAt(latest);
    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    expect(db.schemaVersion, latest, reason: 'run make-migrations');
    await verifier.migrateAndValidate(db, latest);
  });

  test('opening a version 2 database keeps its data', () async {
    final schema = await verifier.schemaAt(2);
    final old = v2.DatabaseAtV2(schema.newConnection());
    await old.into(old.gyms).insert(
      v2.GymsCompanion.insert(id: 'gym-1', name: 'Home Gym'),
    );
    await old.close();

    final db = AppDatabase(schema.newConnection());
    addTearDown(db.close);

    final gyms = await db.select(db.gyms).get();
    expect(gyms.map((g) => g.name), ['Home Gym']);
    // The library is only seeded on a fresh install, not on every open.
    expect(await db.select(db.exercises).get(), isEmpty);
  });

  test('a version bump without a migration step refuses to open', () async {
    final schema = await verifier.schemaAt(2);
    final db = _UnmigratedNextVersion(schema.newConnection());
    addTearDown(db.close);

    await expectLater(
      db.select(db.gyms).get(),
      throwsA(isA<UnsupportedError>()),
    );
  });
}
