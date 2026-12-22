import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/database.dart';
import '../../data/workout_repository.dart';
import '../exercises/exercise_form.dart';

/// Logs an open workout, and edits a finished one. An open workout also gets
/// the running clock, the rest timer, Finish and Discard, and a screen kept
/// awake. Every change is written to the database straight away.
class WorkoutEditorScreen extends ConsumerStatefulWidget {
  const WorkoutEditorScreen({super.key, required this.workoutId});
  final String workoutId;

  @override
  ConsumerState<WorkoutEditorScreen> createState() =>
      _WorkoutEditorScreenState();
}

class _WorkoutEditorScreenState extends ConsumerState<WorkoutEditorScreen> {
  bool _wakelockOn = false;
  bool _leaving = false;

  /// Cards opened or closed by hand, by workout exercise ID. The rest follow
  /// [_isExpanded].
  final _expandedByHand = <String, bool>{};

  WorkoutRepository get _repo => ref.read(workoutRepositoryProvider);

  void _syncWakelock(bool wanted) {
    if (wanted == _wakelockOn) return;
    _wakelockOn = wanted;
    _setWakelock(wanted);
  }

  /// A screen that dims is a nuisance, so a failure here must not interrupt
  /// logging.
  static Future<void> _setWakelock(bool enable) async {
    try {
      await WakelockPlus.toggle(enable: enable);
    } on PlatformException catch (error) {
      debugPrint('Could not change the screen wakelock: $error');
    }
  }

  @override
  void dispose() {
    if (_wakelockOn) _setWakelock(false);
    super.dispose();
  }

  void _leave() {
    _leaving = true;
    if (mounted) context.pop();
  }

  Future<void> _finish(WorkoutDetail detail) async {
    if (detail.completedSets == 0) {
      final discard = await confirm(
        context,
        title: 'No sets completed',
        message: 'A workout needs at least one completed set. Discard it?',
        action: 'Discard',
        destructive: true,
      );
      if (discard) await _deleteAndLeave();
      return;
    }
    final incomplete = detail.incompleteSets;
    final ok = await confirm(
      context,
      title: 'Finish workout?',
      message: incomplete == 0
          ? null
          : '$incomplete ${incomplete == 1 ? 'set' : 'sets'} not completed '
                'will be removed.',
      action: 'Finish',
    );
    if (!ok) return;
    ref.read(restTimerProvider.notifier).stop();
    await _repo.finish(widget.workoutId);
    _leave();
  }

  Future<void> _discard() async {
    final ok = await confirm(
      context,
      title: 'Discard workout?',
      message: 'This removes the workout and everything logged in it.',
      action: 'Discard',
      destructive: true,
    );
    if (ok) await _deleteAndLeave();
  }

  Future<void> _deleteAndLeave() async {
    ref.read(restTimerProvider.notifier).stop();
    _leaving = true;
    await _repo.delete(widget.workoutId);
    if (mounted) context.pop();
  }

  Future<void> _rename(Workout workout) async {
    final name = await promptForText(
      context,
      title: 'Workout name',
      initial: workout.nameSnapshot,
    );
    if (name != null) await _repo.rename(workout.id, name);
  }

  Future<DateTime?> _pickDateTime(DateTime current) async {
    final local = current.toLocal();
    final day = await showDatePicker(
      context: context,
      initialDate: local,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(local),
    );
    if (time == null) return null;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  Future<void> _editStart(Workout workout) async {
    final start = await _pickDateTime(workout.startedAt);
    if (start == null) return;
    final finish = workout.finishedAt!;
    if (!start.isBefore(finish)) {
      _showError('The start has to be before the end.');
      return;
    }
    await _repo.updateTimes(workout.id, startedAt: start, finishedAt: finish);
  }

  Future<void> _editEnd(Workout workout) async {
    final finish = await _pickDateTime(workout.finishedAt!);
    if (finish == null) return;
    if (!workout.startedAt.isBefore(finish)) {
      _showError('The end has to be after the start.');
      return;
    }
    await _repo.updateTimes(
      workout.id,
      startedAt: workout.startedAt,
      finishedAt: finish,
    );
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addExercises(Workout workout) async {
    final ids = await context.push<List<String>>('/exercise-picker');
    if (ids != null && ids.isNotEmpty) {
      await _repo.addExercises(workout.id, ids);
    }
  }

  void _move(WorkoutDetail detail, int index, int delta) {
    final ids = [for (final e in detail.exercises) e.row.id];
    ids.insert(index + delta, ids.removeAt(index));
    _repo.reorderExercises(ids);
  }

  /// An open workout shows the sets of one exercise at a time, the first with
  /// sets to do, so the next set is easy to find. A finished workout
  /// shows everything.
  bool _isExpanded(WorkoutDetail detail, WorkoutExerciseDetail exercise) {
    final byHand = _expandedByHand[exercise.row.id];
    if (byHand != null) return byHand;
    if (detail.workout.finishedAt != null) return true;
    return exercise.row.id == _currentIdOf(detail);
  }

  String? _currentIdOf(WorkoutDetail detail) {
    for (final e in detail.exercises) {
      if (e.sets.any((s) => s.completedAt == null)) return e.row.id;
    }
    return null;
  }

  String? _currentId;
  final _cardKeys = <String, GlobalKey>{};

  /// Brings the current exercise up the screen when the workout opens and each
  /// time the one before it is finished. Scrolling is otherwise left alone.
  void _followCurrent(String? id) {
    if (id == _currentId) return;
    final opening = _currentId == null;
    _currentId = id;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _cardKeys[id]?.currentContext;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.15,
        duration: opening || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  /// `6:00 PM` today, `Fri, Oct 30, 6:00 PM` on any other day.
  static String _startLabel(DateTime local) {
    final now = DateTime.now();
    final today =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    final time = DateFormat.jm().format(local);
    return today ? time : '${DateFormat.MMMEd().format(local)}, $time';
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(workoutDetailProvider(widget.workoutId));
    final settings = ref.watch(settingsProvider);
    final detail = async.value;

    if (detail == null) {
      // Deleted out from under this screen, such as by a restore.
      if (async.hasValue && !_leaving) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !_leaving) _leave();
        });
      }
      return const Scaffold();
    }

    final workout = detail.workout;
    final isOpen = workout.finishedAt == null;
    _syncWakelock(isOpen && settings.keepAwake);
    if (isOpen) _followCurrent(_currentIdOf(detail));

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        leading: IconButton(
          icon: Icon(
            isOpen
                ? Icons.keyboard_arrow_down_rounded
                : Icons.arrow_back_rounded,
          ),
          tooltip: 'Back',
          onPressed: () => context.pop(),
        ),
        centerTitle: true,
        title: isOpen
            ? ElapsedClock(
                start: workout.startedAt,
                style: AppText.numeral(32, color: AppColors.textPrimary),
              )
            : Text('Edit workout', style: archivo(size: 17, weight: 650)),
        actions: [
          if (isOpen)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: const StadiumBorder(),
                ),
                onPressed: () => _finish(detail),
                child: const Text('Finish'),
              ),
            ),
          PopupMenuButton<void>(
            tooltip: 'More',
            itemBuilder: (context) => [
              PopupMenuItem(
                onTap: () => _rename(workout),
                child: const Text('Rename'),
              ),
              if (isOpen)
                PopupMenuItem(onTap: _discard, child: const Text('Discard')),
              if (!isOpen) ...[
                PopupMenuItem(
                  onTap: () => _editStart(workout),
                  child: const Text('Change start time'),
                ),
                PopupMenuItem(
                  onTap: () => _editEnd(workout),
                  child: const Text('Change end time'),
                ),
              ],
            ],
          ),
        ],
      ),
      // Built whole rather than lazily, so the current exercise can always be
      // scrolled to.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(workout.nameSnapshot, style: AppText.title),
                  const SizedBox(height: 3),
                  Text(
                    isOpen
                        ? 'Started ${_startLabel(workout.startedAt.toLocal())}'
                        : '${DateFormat.yMMMEd().format(workout.startedAt.toLocal())}, '
                              '${formatTimeRange(workout.startedAt.toLocal(), workout.finishedAt!.toLocal())}',
                    style: archivo(size: 14, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            for (final (index, exercise) in detail.exercises.indexed)
              KeyedSubtree(
                key: _cardKeys.putIfAbsent(exercise.row.id, GlobalKey.new),
                child: _ExerciseCard(
                  workout: workout,
                  exercise: exercise,
                  unit: settings.unit,
                  restSeconds: settings.restSeconds,
                  expanded: _isExpanded(detail, exercise),
                  onToggle: () => setState(
                    () => _expandedByHand[exercise.row.id] = !_isExpanded(
                      detail,
                      exercise,
                    ),
                  ),
                  onMoveUp: index == 0 ? null : () => _move(detail, index, -1),
                  onMoveDown: index == detail.exercises.length - 1
                      ? null
                      : () => _move(detail, index, 1),
                  onMessage: _showError,
                ),
              ),
            const SizedBox(height: 4),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(AppRadii.card),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add exercise'),
              onPressed: () => _addExercises(workout),
            ),
            // Only once there's nothing left to tick, so it's never in the way.
            if (isOpen &&
                detail.completedSets > 0 &&
                detail.incompleteSets == 0)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: FilledButton(
                  style: primaryButtonStyle,
                  onPressed: () => _finish(detail),
                  child: const Text('Finish workout'),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: isOpen ? const _RestBar() : null,
    );
  }
}

class _ExerciseCard extends ConsumerWidget {
  const _ExerciseCard({
    required this.workout,
    required this.exercise,
    required this.unit,
    required this.restSeconds,
    required this.expanded,
    required this.onToggle,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onMessage,
  });

  final Workout workout;
  final WorkoutExerciseDetail exercise;
  final WeightUnit unit;
  final int restSeconds;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final void Function(String) onMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final previous =
        ref
            .watch(
              previousSetsProvider((exercise.exercise.id, workout.startedAt)),
            )
            .value ??
        const <WorkoutSet>[];
    final repo = ref.read(workoutRepositoryProvider);
    final mode = exercise.exercise.weightMode;
    final exerciseUnit = unitForMode(mode, unit);
    final gymName = ref.watch(gymNamesProvider)[exercise.exercise.gymId];
    final sets = exercise.sets;
    final doneCount = sets.where((s) => s.completedAt != null).length;
    final setCount =
        '$doneCount of ${sets.length} ${sets.length == 1 ? 'set' : 'sets'}';
    final title = exercise.exercise.name;
    final calm = MediaQuery.disableAnimationsOf(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.card,
        borderRadius: const BorderRadius.all(AppRadii.card),
        clipBehavior: Clip.antiAlias,
        child: AnimatedSize(
          duration: calm ? Duration.zero : const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: expanded
              ? _sets(
                  context,
                  repo,
                  title,
                  gymName,
                  setCount,
                  previous,
                  exerciseUnit,
                )
              : _collapsed(title, [?gymName, setCount].join(', '), doneCount),
        ),
      ),
    );
  }

  /// One line for an exercise that isn't being worked on.
  Widget _collapsed(String title, String details, int doneCount) {
    final total = exercise.sets.length;
    return Semantics(
      button: true,
      expanded: false,
      child: InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.cardTitle),
                    const SizedBox(height: 2),
                    Text(details, style: AppText.meta),
                  ],
                ),
              ),
              // More plates than this would squeeze the name.
              if (total <= 6) ...[
                const SizedBox(width: 12),
                PlateRail(
                  total: total,
                  done: doneCount,
                  height: 22,
                  showBar: false,
                  showCurrent: false,
                  decorative: true,
                ),
              ],
              const SizedBox(width: 6),
              const Icon(
                Icons.expand_more_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sets(
    BuildContext context,
    WorkoutRepository repo,
    String title,
    String? gymName,
    String setCount,
    List<WorkoutSet> previous,
    WeightUnit exerciseUnit,
  ) {
    final mode = exercise.exercise.weightMode;
    final sets = exercise.sets;
    final doneCount = sets.where((s) => s.completedAt != null).length;
    final current = sets.indexWhere((s) => s.completedAt == null);
    final isOpen = workout.finishedAt == null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  expanded: true,
                  child: InkWell(
                    onTap: onToggle,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: AppText.cardTitle),
                          if (gymName != null) ...[
                            const SizedBox(height: 2),
                            Text(gymName, style: AppText.meta),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PopupMenuButton<void>(
                tooltip: 'Exercise options',
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: AppColors.textSecondary,
                ),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    onTap: () =>
                        showExerciseForm(context, existing: exercise.exercise),
                    child: const Text('Edit exercise'),
                  ),
                  PopupMenuItem(
                    enabled: onMoveUp != null,
                    onTap: onMoveUp,
                    child: const Text('Move up'),
                  ),
                  PopupMenuItem(
                    enabled: onMoveDown != null,
                    onTap: onMoveDown,
                    child: const Text('Move down'),
                  ),
                  PopupMenuItem(
                    onTap: () => repo.removeExercise(exercise.row.id),
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 4, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: PlateRail(
                    total: sets.length,
                    done: doneCount,
                    decorative: true,
                  ),
                ),
                const SizedBox(width: 10),
                Text(setCount, style: AppText.meta),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, bottom: 2),
            child: _SetLayout(
              number: const _ColumnLabel('Set'),
              previous: const _ColumnLabel('Last time'),
              weight: _ColumnLabel(
                mode == WeightMode.pin ? 'Pin' : exerciseUnit.label,
              ),
              reps: const _ColumnLabel('Reps'),
              done: const SizedBox.shrink(),
            ),
          ),
          for (final (index, set) in sets.indexed)
            Dismissible(
              key: ValueKey('dismiss-${set.id}'),
              direction: DismissDirection.endToStart,
              onDismissed: (_) => repo.deleteSet(set.id),
              background: Container(
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 16),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
              ),
              child: _SetRow(
                key: ValueKey(set.id),
                number: index + 1,
                isCurrent: isOpen && index == current,
                set: set,
                previous: index < previous.length ? previous[index] : null,
                unit: exerciseUnit,
                mode: mode,
                workout: workout,
                restSeconds: restSeconds,
                onMessage: onMessage,
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 2),
            child: TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.add_rounded, size: 20),
              label: const Text('Add set'),
              onPressed: () => repo.addSet(exercise.row.id),
            ),
          ),
        ],
      ),
    );
  }
}

class _ColumnLabel extends StatelessWidget {
  const _ColumnLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: archivo(size: 12, color: AppColors.textSecondary),
    );
  }
}

/// The columns shared by the header row and the set rows.
class _SetLayout extends StatelessWidget {
  const _SetLayout({
    required this.number,
    required this.previous,
    required this.weight,
    required this.reps,
    required this.done,
  });

  final Widget number;
  final Widget previous;
  final Widget weight;
  final Widget reps;
  final Widget done;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 28, child: number),
        Expanded(flex: 5, child: previous),
        const SizedBox(width: 6),
        Expanded(flex: 4, child: weight),
        const SizedBox(width: 8),
        Expanded(flex: 3, child: reps),
        const SizedBox(width: 8),
        SizedBox(width: 44, child: Center(child: done)),
      ],
    );
  }
}

class _SetRow extends ConsumerStatefulWidget {
  const _SetRow({
    super.key,
    required this.number,
    required this.isCurrent,
    required this.set,
    required this.previous,
    required this.unit,
    required this.mode,
    required this.workout,
    required this.restSeconds,
    required this.onMessage,
  });

  final int number;

  /// The first set still to do in an open workout, drawn in plate yellow.
  final bool isCurrent;
  final WorkoutSet set;
  final WorkoutSet? previous;

  /// The exercise's unit, already resolved against the app setting.
  final WeightUnit unit;
  final WeightMode? mode;
  final Workout workout;
  final int restSeconds;
  final void Function(String) onMessage;

  @override
  ConsumerState<_SetRow> createState() => _SetRowState();
}

class _SetRowState extends ConsumerState<_SetRow> {
  late final _weight = TextEditingController(text: _loadText());
  late final _reps = TextEditingController(
    text: widget.set.reps?.toString() ?? '',
  );
  final _weightFocus = FocusNode();
  final _repsFocus = FocusNode();

  WorkoutRepository get _repo => ref.read(workoutRepositoryProvider);

  /// Whether this row's load field holds a pin rather than a weight. A
  /// completed set keeps what it was logged with, even if the exercise has
  /// changed since.
  bool get _isPin {
    final set = widget.set;
    if (set.completedAt != null && (set.pin != null || set.weightKg != null)) {
      return set.pin != null;
    }
    return widget.mode == WeightMode.pin;
  }

  String _loadText() {
    final set = widget.set;
    if (_isPin) return set.pin?.toString() ?? '';
    return set.weightKg == null ? '' : formatWeight(set.weightKg!, widget.unit);
  }

  double? _parseWeight(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  @override
  void didUpdateWidget(_SetRow old) {
    super.didUpdateWidget(old);
    // Never rewrite a field while it's being typed in: the database value is
    // just an echo of the same keystrokes.
    if (!_weightFocus.hasFocus) {
      final text = _loadText();
      if (_weight.text != text) _weight.text = text;
    }
    if (!_repsFocus.hasFocus) {
      final text = widget.set.reps?.toString() ?? '';
      if (_reps.text != text) _reps.text = text;
    }
  }

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    _weightFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  void _onWeightChanged(String text) {
    if (_isPin) {
      _repo.updateSetPin(widget.set.id, int.tryParse(text));
      return;
    }
    if (text.trim().isEmpty) {
      _repo.updateSetWeight(widget.set.id, null);
      return;
    }
    final value = _parseWeight(text);
    if (value != null) {
      _repo.updateSetWeight(widget.set.id, widget.unit.toKg(value));
    }
  }

  void _onRepsChanged(String text) {
    _repo.updateSetReps(widget.set.id, int.tryParse(text));
  }

  Future<void> _toggleDone() async {
    final set = widget.set;
    if (set.completedAt != null) {
      await _repo.uncompleteSet(set.id);
      return;
    }

    // An empty field takes the value from last time, shown as its hint.
    final previous = widget.previous;
    final int? pin;
    final double? weightKg;
    if (_isPin) {
      pin = int.tryParse(_weight.text) ?? previous?.pin;
      weightKg = null;
      if (pin == null || pin < 1) {
        widget.onMessage('Enter the pin number first.');
        return;
      }
    } else {
      pin = null;
      final typedWeight = _parseWeight(_weight.text);
      weightKg = typedWeight != null
          ? widget.unit.toKg(typedWeight)
          : previous?.weightKg ?? 0;
    }
    final reps = int.tryParse(_reps.text) ?? previous?.reps;
    if (reps == null || reps < 1) {
      widget.onMessage('Enter your reps first.');
      return;
    }

    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    final finishedAt = widget.workout.finishedAt;
    await _repo.completeSet(
      set.id,
      weightKg: weightKg,
      pin: pin,
      reps: reps,
      at: finishedAt ?? DateTime.now(),
    );
    if (finishedAt == null) {
      ref.read(restTimerProvider.notifier).start(widget.restSeconds);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.set.completedAt != null;
    final previous = widget.previous;
    final isPin = _isPin;
    // A hint is only useful if it's the same kind of number as this field.
    final String? loadHint;
    if (isPin) {
      loadHint = previous?.pin?.toString();
    } else {
      loadHint = previous?.weightKg == null
          ? null
          : formatWeight(previous!.weightKg!, widget.unit);
    }

    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 3, bottom: 3),
      child: _SetLayout(
        number: Text(
          '${widget.number}',
          style: AppText.numeral(
            22,
            color: widget.isCurrent
                ? AppColors.accent
                : AppColors.textSecondary,
          ),
        ),
        previous: Text(
          previous == null
              ? '-'
              : '${previous.pin != null ? 'Pin ${previous.pin}' : formatWeight(previous.weightKg ?? 0, widget.unit)}'
                    ' × ${previous.reps ?? 0}',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
          style: archivo(size: 13, color: AppColors.textSecondary),
        ),
        weight: _SetField(
          label: '${isPin ? 'Pin' : 'Weight'} for set ${widget.number}',
          controller: _weight,
          focusNode: _weightFocus,
          hint: loadHint,
          decimal: !isPin,
          done: done,
          onChanged: _onWeightChanged,
        ),
        reps: _SetField(
          label: 'Reps for set ${widget.number}',
          controller: _reps,
          focusNode: _repsFocus,
          hint: previous?.reps?.toString(),
          decimal: false,
          done: done,
          onChanged: _onRepsChanged,
        ),
        done: IconButton(
          tooltip: done
              ? 'Mark set ${widget.number} not done'
              : 'Mark set ${widget.number} done',
          style: IconButton.styleFrom(
            fixedSize: const Size(44, 44),
            minimumSize: const Size(44, 44),
            padding: EdgeInsets.zero,
            backgroundColor: done ? AppColors.done : Colors.transparent,
            foregroundColor: AppColors.onDone,
            shape: RoundedRectangleBorder(
              borderRadius: const BorderRadius.all(AppRadii.control),
              side: done
                  ? BorderSide.none
                  : BorderSide(
                      color: widget.isCurrent
                          ? AppColors.accent
                          : AppColors.outline,
                      width: 2,
                    ),
            ),
          ),
          icon: done
              ? const Icon(Icons.check_rounded, size: 24)
              : const SizedBox(width: 24, height: 24),
          onPressed: _toggleDone,
        ),
      ),
    );
  }
}

class _SetField extends StatelessWidget {
  const _SetField({
    required this.label,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.decimal,
    required this.done,
    required this.onChanged,
  });

  final String label;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String? hint;
  final bool decimal;

  /// A completed set's numbers sit on the card without a field behind them.
  final bool done;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textAlign: TextAlign.center,
        textInputAction: TextInputAction.next,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            decimal ? RegExp(r'[0-9.,]') : RegExp(r'[0-9]'),
          ),
          LengthLimitingTextInputFormatter(decimal ? 6 : 4),
        ],
        style: AppText.numeral(24, color: AppColors.textPrimary),
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          hintStyle: AppText.numeral(24, color: AppColors.textSecondary),
          filled: true,
          fillColor: done ? Colors.transparent : AppColors.field,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

/// The countdown shown after a set is completed.
class _RestBar extends ConsumerStatefulWidget {
  const _RestBar();

  @override
  ConsumerState<_RestBar> createState() => _RestBarState();
}

class _RestBarState extends ConsumerState<_RestBar> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final end = ref.read(restTimerProvider);
      if (end == null) return;
      if (!end.isAfter(DateTime.now())) {
        HapticFeedback.heavyImpact();
        ref.read(restTimerProvider.notifier).expire();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final end = ref.watch(restTimerProvider);
    if (end == null) return const SizedBox.shrink();
    final controller = ref.read(restTimerProvider.notifier);
    final buttonStyle = TextButton.styleFrom(
      foregroundColor: AppColors.onAccent,
      backgroundColor: AppColors.onAccent.withValues(alpha: 0.1),
      minimumSize: const Size(52, 44),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    );
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
        decoration: const BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.all(AppRadii.card),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Rest',
                    style: archivo(
                      size: 13,
                      weight: 650,
                      color: AppColors.onAccent,
                    ),
                  ),
                  Text(
                    formatClock(end.difference(DateTime.now())),
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    softWrap: false,
                    style: AppText.numeral(40, color: AppColors.onAccent),
                  ),
                ],
              ),
            ),
            TextButton(
              style: buttonStyle,
              onPressed: () => controller.adjust(-15),
              child: const Text('−15'),
            ),
            const SizedBox(width: 6),
            TextButton(
              style: buttonStyle,
              onPressed: () => controller.adjust(15),
              child: const Text('+15'),
            ),
            const SizedBox(width: 6),
            TextButton(
              style: buttonStyle,
              onPressed: controller.stop,
              child: const Text('Skip'),
            ),
          ],
        ),
      ),
    );
  }
}
