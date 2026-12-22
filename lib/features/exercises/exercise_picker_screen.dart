import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../../data/seed_exercises.dart';
import 'exercise_form.dart';

/// Search the library by name and category, and pick one or more exercises.
/// Pops with the chosen exercise IDs in the order they were tapped.
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _selected = <String>[];
  String _query = '';
  String? _category;
  String? _gymId;

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  Future<void> _createExercise() async {
    final id = await showExerciseForm(context, initialCategory: _category);
    if (id != null && mounted) setState(() => _selected.add(id));
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final exercises = [
      for (final exercise in ref.watch(exercisesProvider).value ?? const [])
        if (exercise.archivedAt == null &&
            (_category == null || exercise.category == _category) &&
            // A gym's view keeps free weights and generic exercises, since
            // those can be done anywhere.
            (_gymId == null ||
                exercise.gymId == null ||
                exercise.gymId == _gymId) &&
            exercise.name.toLowerCase().contains(query))
          exercise,
    ];

    final gyms = ref.watch(gymsProvider).value ?? const <Gym>[];
    final gymNames = ref.watch(gymNamesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Add exercises'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'New exercise',
            onPressed: _createExercise,
          ),
        ],
      ),
      body: Column(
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
          if (gyms.isNotEmpty)
            FilterRow<String>(
              options: {for (final gym in gyms) gym.id: gym.name},
              selected: _gymId,
              onChanged: (value) => setState(() => _gymId = value),
            ),
          Expanded(
            child: exercises.isEmpty
                ? EmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matches',
                    message: 'Try another name or filter, or add it yourself.',
                    action: OutlinedButton(
                      onPressed: _createExercise,
                      child: const Text('New exercise'),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: exercises.length,
                    itemBuilder: (context, index) {
                      final exercise = exercises[index];
                      return CheckboxListTile(
                        value: _selected.contains(exercise.id),
                        title: Text(exercise.name),
                        subtitle: Text(
                          [
                            exercise.category,
                            ?gymNames[exercise.gymId],
                          ].join(', '),
                        ),
                        onChanged: (_) => _toggle(exercise.id),
                      );
                    },
                  ),
          ),
        ],
      ),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: FilledButton(
                  style: primaryButtonStyle,
                  onPressed: () => context.pop(List<String>.of(_selected)),
                  child: Text(
                    'Add ${_selected.length} '
                    '${_selected.length == 1 ? 'exercise' : 'exercises'}',
                  ),
                ),
              ),
            ),
    );
  }
}
