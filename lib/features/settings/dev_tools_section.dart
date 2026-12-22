import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/widgets.dart';
import '../../data/backup.dart';

const mockDataAsset = 'assets/dev/mock_data.json';

/// Shortcuts for development. Settings only shows them in debug builds.
class DevToolsSection extends ConsumerWidget {
  const DevToolsSection({super.key});

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    String doneMessage,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    ref.read(restTimerProvider.notifier).stop();
    await action();
    messenger.showSnackBar(SnackBar(content: Text(doneMessage)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    return Column(
      children: [
        GroupedTile(
          index: 0,
          count: 2,
          title: const Text('Load mock data'),
          trailing: const _Icon(Icons.dataset_outlined),
          onTap: () => _run(context, ref, 'Mock data loaded', () async {
            final source = await rootBundle.loadString(mockDataAsset);
            await replaceAllData(db, parseBackup(source));
          }),
        ),
        GroupedTile(
          index: 1,
          count: 2,
          title: const Text('Clear all data'),
          trailing: const _Icon(Icons.delete_sweep_outlined),
          onTap: () =>
              _run(context, ref, 'All data cleared', db.resetToFreshInstall),
        ),
      ],
    );
  }
}

class _Icon extends StatelessWidget {
  const _Icon(this.icon);
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Icon(icon, color: AppColors.textSecondary),
  );
}
