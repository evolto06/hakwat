import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../../data/seed_exercises.dart';
import 'exercise_form.dart';

class ExerciseLibraryScreen extends ConsumerStatefulWidget {
  const ExerciseLibraryScreen({super.key});

  @override
  ConsumerState<ExerciseLibraryScreen> createState() =>
      _ExerciseLibraryScreenState();
}

class _ExerciseLibraryScreenState extends ConsumerState<ExerciseLibraryScreen> {
  bool _showArchived = false;
  String _query = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(exercisesProvider).value ?? const <Exercise>[];
    final query = _query.trim().toLowerCase();
    final visible = [
      for (final exercise in all)
        if ((exercise.archivedAt != null) == _showArchived &&
            (_category == null || exercise.category == _category) &&
            exercise.name.toLowerCase().contains(query))
          exercise,
    ];
    final archivedCount = all.where((e) => e.archivedAt != null).length;
    final gymCount = ref.watch(gymsProvider).value?.length ?? 0;
    final filtering = query.isNotEmpty || _category != null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: TabHeader(
                _showArchived ? 'Archived' : 'Exercises',
                actions: [
                  if (_showArchived)
                    TextButton(
                      onPressed: () => setState(() => _showArchived = false),
                      child: const Text('Done'),
                    )
                  else
                    IconButton(
                      icon: const Icon(Icons.add_rounded),
                      color: AppColors.accent,
                      tooltip: 'New exercise',
                      onPressed: () =>
                          showExerciseForm(context, initialCategory: _category),
                    ),
                ],
              ),
            ),
            PinnedHeaderSliver(
              child: ColoredBox(
                color: AppColors.background,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: ExerciseSearchField(
                        onChanged: (value) => setState(() => _query = value),
                      ),
                    ),
                    FilterRow<String>(
                      options: {for (final c in categories) c: c},
                      selected: _category,
                      onChanged: (value) => setState(() => _category = value),
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
            if (!filtering && !_showArchived)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                sliver: SliverToBoxAdapter(
                  child: GroupedTile(
                    index: 0,
                    count: 1,
                    title: const Text('Gyms'),
                    subtitle: Text(
                      gymCount == 0
                          ? 'Keep each gym\'s machines apart'
                          : '$gymCount ${gymCount == 1 ? 'gym' : 'gyms'}',
                    ),
                    trailing: const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    onTap: () => context.push('/gyms'),
                  ),
                ),
              ),
            if (visible.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: filtering ? Icons.search_off_rounded : Icons.list_alt,
                  title: filtering
                      ? 'No matches'
                      : _showArchived
                      ? 'Nothing archived'
                      : 'No exercises',
                  message: filtering
                      ? 'Try another name or muscle group.'
                      : _showArchived
                      ? 'Archived exercises show up here.'
                      : 'Tap + to add an exercise.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                sliver: SliverList.list(
                  children: [
                    for (final category in {
                      ...categories,
                      ...visible.map((e) => e.category),
                    })
                      ..._section(category, visible),
                  ],
                ),
              ),
            if (!filtering && !_showArchived && archivedCount > 0)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                    ),
                    onPressed: () => setState(() => _showArchived = true),
                    child: Text('Show archived ($archivedCount)'),
                  ),
                ),
              ),
            const SliverPadding(
              padding: EdgeInsets.only(bottom: listBottomPadding),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(String category, List<Exercise> visible) {
    final items = visible.where((e) => e.category == category).toList();
    if (items.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10, left: 8),
        child: Text(category, style: AppText.sectionLabel),
      ),
      for (final (index, exercise) in items.indexed)
        GroupedTile(
          index: index,
          count: items.length,
          title: Text(exercise.name),
          subtitle: _details(exercise),
          trailing: _Menu(exercise: exercise),
          onTap: () => showExerciseForm(context, existing: exercise),
        ),
    ];
  }

  /// The gym and logging mode, left out where there's nothing to say.
  Widget? _details(Exercise exercise) {
    final gymName = ref.watch(gymNamesProvider)[exercise.gymId];
    final parts = [
      ?gymName,
      if (gymName == null && exercise.isMachine) 'Machine',
      ?exercise.weightMode?.label,
    ];
    return parts.isEmpty ? null : Text(parts.join(', '));
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.exercise});
  final Exercise exercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(exerciseRepositoryProvider);
    final archived = exercise.archivedAt != null;
    // Opened above the tab's own navigator, so the nav bar can't cover it.
    return PopupMenuButton<void>(
      useRootNavigator: true,
      tooltip: 'Exercise options',
      icon: const Icon(Icons.more_horiz, color: AppColors.textSecondary),
      itemBuilder: (context) => [
        PopupMenuItem(
          onTap: () => showExerciseForm(context, existing: exercise),
          child: const Text('Edit'),
        ),
        if (exercise.isMachine && exercise.gymId == null)
          PopupMenuItem(
            onTap: () => showExerciseForm(context, template: exercise),
            child: const Text('Add to a gym'),
          ),
        PopupMenuItem(
          onTap: () => archived
              ? repo.unarchive(exercise.id)
              : repo.archive(exercise.id),
          child: Text(archived ? 'Restore' : 'Archive'),
        ),
      ],
    );
  }
}
