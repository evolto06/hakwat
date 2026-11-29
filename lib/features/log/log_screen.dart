import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/providers.dart';
import '../../app/theme.dart';
import '../../core/format.dart';
import '../../core/widgets.dart';
import '../../data/workout_repository.dart';

class _Month {
  _Month(this.first);
  final DateTime first;
  final List<WorkoutSummary> workouts = [];
}

List<_Month> _groupByMonth(List<WorkoutSummary> workouts) {
  final months = <_Month>[];
  for (final summary in workouts) {
    final local = summary.workout.startedAt.toLocal();
    if (months.isEmpty ||
        months.last.first.year != local.year ||
        months.last.first.month != local.month) {
      months.add(_Month(DateTime(local.year, local.month)));
    }
    months.last.workouts.add(summary);
  }
  return months;
}

class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  final _listKey = GlobalKey();
  final _monthKeys = <DateTime, GlobalKey>{};
  final _monthInView = ValueNotifier<DateTime?>(null);
  List<_Month> _months = const [];

  @override
  void dispose() {
    _monthInView.dispose();
    super.dispose();
  }

  /// The month in view is the last section whose header has reached the top of
  /// the list. Only sections near the screen are built, and those are the only
  /// ones that can qualify.
  void _updateMonthInView() {
    final listBox = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (listBox == null || !listBox.attached) return;
    final top = listBox.localToGlobal(Offset.zero).dy;

    DateTime? current;
    for (final month in _months) {
      final context = _monthKeys[month.first]?.currentContext;
      final box = context?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy <= top + 1) current = month.first;
    }
    _monthInView.value = current ?? _firstBuiltMonth();
  }

  /// Scroll notifications arrive before layout, so header positions are only
  /// current once the frame is done.
  void _updateAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateMonthInView();
    });
  }

  DateTime? _firstBuiltMonth() {
    for (final month in _months) {
      if (_monthKeys[month.first]?.currentContext != null) return month.first;
    }
    return _months.isEmpty ? null : _months.first.first;
  }

  @override
  Widget build(BuildContext context) {
    final log = ref.watch(logProvider);
    _months = _groupByMonth(log.value ?? const []);
    _updateAfterFrame();

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: tabToolbarHeight,
        leading: const MenuButton(),
        title: ValueListenableBuilder(
          valueListenable: _monthInView,
          builder: (context, month, _) =>
              TabTitle(month == null ? 'Log' : DateFormat.MMMM().format(month)),
        ),
      ),
      body: switch (log) {
        AsyncValue(hasValue: false, hasError: false) => const SizedBox.shrink(),
        AsyncError(:final error) => Center(child: Text('$error')),
        _ when _months.isEmpty => const EmptyState(
          icon: Icons.history,
          title: 'No workouts yet',
          message: 'Workouts you log will show up here.',
        ),
        _ => NotificationListener<ScrollNotification>(
          onNotification: (_) {
            _updateAfterFrame();
            return false;
          },
          child: ListView.builder(
            key: _listKey,
            padding: const EdgeInsets.only(bottom: listBottomPadding),
            itemCount: _months.length,
            itemBuilder: (context, index) {
              final month = _months[index];
              return _MonthSection(
                key: _monthKeys.putIfAbsent(month.first, GlobalKey.new),
                month: month,
              );
            },
          ),
        ),
      },
    );
  }
}

class _MonthSection extends StatelessWidget {
  const _MonthSection({super.key, required this.month});
  final _Month month;

  @override
  Widget build(BuildContext context) {
    final count = month.workouts.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          DateFormat.yMMMM().format(month.first),
          trailing: '$count ${count == 1 ? 'workout' : 'workouts'}',
        ),
        for (final summary in month.workouts) _WorkoutCard(summary: summary),
      ],
    );
  }
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.summary});
  final WorkoutSummary summary;

  @override
  Widget build(BuildContext context) {
    final workout = summary.workout;
    final date = workout.startedAt.toLocal();
    final duration = summary.duration;
    final sets = summary.lines.fold(0, (sum, line) => sum + line.completedSets);
    final open = summary.isOpen;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(AppRadii.card),
          side: open
              ? const BorderSide(color: AppColors.accent, width: 2)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(
            open ? '/workout/${workout.id}' : '/history/${workout.id}',
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 46, child: _DateRail(date: date)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(workout.nameSnapshot, style: AppText.cardTitle),
                      const SizedBox(height: 3),
                      if (open)
                        Text(
                          'In progress',
                          style: archivo(
                            size: 13,
                            weight: 650,
                            color: AppColors.accent,
                          ),
                        )
                      else
                        Text(
                          [
                            if (duration != null) formatDuration(duration),
                            '$sets ${sets == 1 ? 'set' : 'sets'}',
                          ].join(', '),
                          style: AppText.meta,
                        ),
                      const SizedBox(height: 8),
                      if (summary.lines.isEmpty)
                        Text('No sets completed', style: _lineStyle)
                      else
                        for (final line in summary.lines)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                SizedBox(
                                  width: 22,
                                  child: Text(
                                    '${line.completedSets}',
                                    style: AppText.numeral(
                                      17,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    line.exerciseName,
                                    style: _lineStyle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static final _lineStyle = archivo(
    size: 14,
    height: 1.3,
    color: AppColors.textBody,
  );
}

class _DateRail extends StatelessWidget {
  const _DateRail({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text('${date.day}', style: AppText.numeral(40)),
        const SizedBox(height: 2),
        Text(DateFormat.E().format(date), style: AppText.meta),
      ],
    );
  }
}
