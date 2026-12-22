# hakwat

An offline workout logger for Android, built with Flutter. Data stays on the device in SQLite and can be exported to a JSON file.

#Features:
- - Gym specific workouts and exercises
  - Full export capability
  - Rest timers
    

## Commands

```sh
flutter run                              # debug build on a connected device
flutter test                             # all tests
flutter analyze

dart run build_runner build              # after changing lib/data/tables.dart or database.dart
dart run tool/generate_mock_data.dart    # rewrites assets/dev/mock_data.json
```

## Trying it with mock data

Debug builds have a **Dev tools** section at the end of Settings (the gear on the Train tab):

- **Load mock data** replaces everything in the app with `assets/dev/mock_data.json`.
- **Clear all data** returns the app to how a fresh install looks.

## Finding your way around

The bottom bar is the only navigation:

- **Train**: this week, the next workout, and every routine
- **History**: past workouts by month
- **Progress**: volume, bodyweight, totals and muscle groups
- **Exercises**: the exercise library and gyms

Settings, export and restore are behind the gear on Train. While a workout is open, the other tabs show a bar that leads back to it.

## Layout

| Path | Contents |
|---|---|
| `lib/app` | Theme, router, tab shell, Riverpod providers |
| `lib/data` | Drift tables, repositories, statistics, JSON export and restore |
| `lib/features` | One folder per area of the app |
| `lib/services` | Rest alert notifications |
| `docs/mockup` | The screenshots the first version of the UI was based on |

## Changing the database structure

Data from schema version 2 onwards is kept across upgrades. Older databases held only mock data and are rebuilt from scratch. To change a table:

1. Edit `lib/data/tables.dart` and bump `schemaVersion` in `lib/data/database.dart`.
2. Run `dart run build_runner build`, then `dart run drift_dev make-migrations`. This saves a dump of the new schema in `drift_schemas/`, writes step helpers next to the database, and adds a test for the upgrade under `test/drift/`.
3. Write the step in `AppDatabase.migration`. Until it exists, opening an older database fails instead of losing data.
4. If the export format changes too, bump `currentSchemaVersion` in `lib/data/backup.dart` and add an import step.

Release builds are still signed with the debug key, and the app ID isn't final. Changing either means a fresh install, so export your data first.
