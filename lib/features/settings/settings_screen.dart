import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/library_repositories.dart';
import 'backup_section.dart';
import 'dev_tools_section.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _restOptions = [0, 30, 45, 60, 90, 120, 150, 180, 240, 300];
  static const _pinOptions = [5, 10, 15, 20, 25];

  String _restLabel(int seconds) {
    if (seconds == 0) return 'Off';
    return seconds < 60
        ? '$seconds s'
        : formatClock(Duration(seconds: seconds));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final repo = ref.read(settingsRepositoryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: listBottomPadding),
        children: [
          const SectionHeader('Weights'),
          _Group(
            children: [
              (index, count) => GroupedTile(
                index: index,
                count: count,
                title: const Text('Default unit'),
                subtitle: const Text('Exercises can set their own'),
                trailing: SegmentedButton<WeightUnit>(
                  showSelectedIcon: false,
                  segments: [
                    for (final unit in WeightUnit.values)
                      ButtonSegment(value: unit, label: Text(unit.label)),
                  ],
                  selected: {settings.unit},
                  onSelectionChanged: (value) =>
                      repo.set(AppSettings.unitKey, value.single.name),
                ),
              ),
              (index, count) => GroupedTile(
                index: index,
                count: count,
                title: const Text('Pin increment'),
                subtitle: const Text(
                  'Estimates the weight of pin sets in volume. Real stacks '
                  'vary by machine.',
                ),
                trailing: _Picker(
                  value: _pinOptions.contains(settings.pinIncrementLb)
                      ? settings.pinIncrementLb
                      : defaultPinIncrementLb,
                  options: {for (final lb in _pinOptions) lb: '$lb lb'},
                  onChanged: (value) =>
                      repo.set(AppSettings.pinIncrementKey, '$value'),
                ),
              ),
            ],
          ),
          const SectionHeader('During a workout'),
          _Group(
            children: [
              (index, count) => GroupedTile(
                index: index,
                count: count,
                title: const Text('Rest timer'),
                subtitle: const Text('Starts when you complete a set'),
                trailing: _Picker(
                  value: _restOptions.contains(settings.restSeconds)
                      ? settings.restSeconds
                      : 90,
                  options: {
                    for (final seconds in _restOptions)
                      seconds: _restLabel(seconds),
                  },
                  onChanged: (value) =>
                      repo.set(AppSettings.restSecondsKey, '$value'),
                ),
              ),
              (index, count) => _SwitchTile(
                index: index,
                count: count,
                title: 'Rest alert',
                subtitle: 'Notifies you when rest ends, even when locked',
                value: settings.restAlert,
                onChanged: (value) async {
                  await repo.set(AppSettings.restAlertKey, '$value');
                  if (value) {
                    await ref.read(restAlertsProvider).requestPermission();
                  }
                },
              ),
              (index, count) => _SwitchTile(
                index: index,
                count: count,
                title: 'Keep screen awake',
                subtitle: 'While a workout is open on screen',
                value: settings.keepAwake,
                onChanged: (value) =>
                    repo.set(AppSettings.keepAwakeKey, '$value'),
              ),
            ],
          ),
          const SectionHeader('Your data'),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: BackupSection(),
          ),
          if (kDebugMode) ...[
            const SectionHeader('Dev tools'),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: DevToolsSection(),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tiles stacked as one group, each told its place in it.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget Function(int index, int count)> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          for (final (index, build) in children.indexed)
            build(index, children.length),
        ],
      ),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.index,
    required this.count,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final int index;
  final int count;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    // Merged so a screen reader reads the name together with its switch.
    return MergeSemantics(
      child: GroupedTile(
        index: index,
        count: count,
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Switch(value: value, onChanged: onChanged),
        onTap: () => onChanged(!value),
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.value,
    required this.options,
    required this.onChanged,
  });
  final int value;
  final Map<int, String> options;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 12, right: 4),
      child: DropdownButton<int>(
        value: value,
        underline: const SizedBox.shrink(),
        dropdownColor: AppColors.field,
        borderRadius: const BorderRadius.all(AppRadii.control),
        items: [
          for (final MapEntry(key: option, value: label) in options.entries)
            DropdownMenuItem(value: option, child: Text(label)),
        ],
        onChanged: (option) => onChanged(option!),
      ),
    );
  }
}
