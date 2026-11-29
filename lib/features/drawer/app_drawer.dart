import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/widgets.dart';
import '../../data/backup.dart';

const mockDataAsset = 'assets/dev/mock_data.json';

class AppDrawer extends ConsumerWidget {
  const AppDrawer({super.key});

  void _open(BuildContext context, String route) {
    Navigator.pop(context);
    context.push(route);
  }

  Future<void> _devAction(
    BuildContext context,
    WidgetRef ref,
    String doneMessage,
    Future<void> Function() action,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    ref.read(restTimerProvider.notifier).stop();
    await action();
    messenger.showSnackBar(SnackBar(content: Text(doneMessage)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomLeft,
                      child: Text(
                        'hakwat',
                        style: AppText.display.copyWith(
                          fontSize: 44,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6),
                    child: PlateRail(
                      total: 3,
                      done: 2,
                      height: 22,
                      showBar: false,
                      decorative: true,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.list_alt),
              title: const Text('Exercises'),
              onTap: () => _open(context, '/exercises'),
            ),
            ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('Gyms'),
              onTap: () => _open(context, '/gyms'),
            ),
            ListTile(
              leading: const Icon(Icons.monitor_weight_outlined),
              title: const Text('Bodyweight'),
              onTap: () => _open(context, '/bodyweight'),
            ),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              onTap: () => _open(context, '/settings'),
            ),
            ListTile(
              leading: const Icon(Icons.import_export),
              title: const Text('Export and restore'),
              onTap: () => _open(context, '/backup'),
            ),
            if (kDebugMode) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Divider(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
                child: Text('Dev tools', style: AppText.sectionLabel),
              ),
              ListTile(
                leading: const Icon(Icons.dataset_outlined),
                title: const Text('Load mock data'),
                onTap: () =>
                    _devAction(context, ref, 'Mock data loaded', () async {
                      final source = await rootBundle.loadString(mockDataAsset);
                      await replaceAllData(
                        ref.read(databaseProvider),
                        parseBackup(source),
                      );
                    }),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: const Text('Clear all data'),
                onTap: () => _devAction(
                  context,
                  ref,
                  'All data cleared',
                  () => ref.read(databaseProvider).resetToFreshInstall(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
