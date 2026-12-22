import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/format.dart';
import '../data/database.dart';
import 'providers.dart';
import 'theme.dart';

/// The four tabs. This bar is the app's only navigation. While a workout is
/// open, every tab but Train (which has its own Resume card) also shows a way
/// back to it above the bar.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openWorkoutProvider).value;
    final onTrain = shell.currentIndex == 0;
    return PopScope(
      // Back returns to Train first, and leaves the app from there.
      canPop: onTrain,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) shell.goBranch(0);
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (open != null && !onTrain) _ResumeBar(workout: open),
            NavigationBar(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: (index) => shell.goBranch(
                index,
                initialLocation: index == shell.currentIndex,
              ),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.fitness_center_rounded),
                  label: 'Train',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_today_rounded),
                  label: 'History',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_rounded),
                  label: 'Progress',
                ),
                NavigationDestination(
                  icon: Icon(Icons.format_list_bulleted_rounded),
                  label: 'Exercises',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The open workout's name and clock, or the rest countdown while resting.
class _ResumeBar extends ConsumerStatefulWidget {
  const _ResumeBar({required this.workout});
  final Workout workout;

  @override
  ConsumerState<_ResumeBar> createState() => _ResumeBarState();
}

class _ResumeBarState extends ConsumerState<_ResumeBar> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final restEnd = ref.watch(restTimerProvider);
    final resting = restEnd != null && restEnd.isAfter(now);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Material(
        color: AppColors.accent,
        borderRadius: const BorderRadius.all(AppRadii.card),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/workout/${widget.workout.id}'),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      resting ? 'Resting' : 'Resume workout',
                      style: archivo(
                        size: 16,
                        weight: 700,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    resting
                        ? formatClock(restEnd.difference(now))
                        : formatElapsed(widget.workout.startedAt, now),
                    style: AppText.numeral(26, color: AppColors.onAccent),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
