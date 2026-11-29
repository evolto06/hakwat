import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/widgets.dart';
import 'theme.dart';
import '../features/drawer/app_drawer.dart';
import '../features/workout/workout_button.dart';

/// The three tabs, with the drawer and the Start/Resume button above them.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: shellScaffoldKey,
      drawer: const AppDrawer(),
      body: shell,
      floatingActionButton: const WorkoutButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.card)),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (index) => shell.goBranch(
            index,
            initialLocation: index == shell.currentIndex,
          ),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.format_list_bulleted_rounded),
              label: 'Log',
            ),
            NavigationDestination(
              icon: Icon(Icons.layers_outlined),
              selectedIcon: Icon(Icons.layers_rounded),
              label: 'Routines',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_rounded),
              label: 'Statistics',
            ),
          ],
        ),
      ),
    );
  }
}
