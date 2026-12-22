import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'format.dart';

/// Lets a tab's app bar open the drawer on the scaffold that holds the tabs.
final shellScaffoldKey = GlobalKey<ScaffoldState>();

class MenuButton extends StatelessWidget {
  const MenuButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.menu),
      tooltip: 'Menu',
      onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
    );
  }
}

/// The title of a tab, in the condensed display cut.
class TabTitle extends StatelessWidget {
  const TabTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
      style: AppText.display.copyWith(
        fontSize: 38,
        color: AppColors.textPrimary,
      ),
    );
  }
}

/// Toolbar height for tabs, which carry the larger [TabTitle].
const tabToolbarHeight = 68.0;

/// The top of a tab: its name in the condensed display cut, with any actions on
/// the right.
class TabHeader extends StatelessWidget {
  const TabHeader(
    this.title, {
    super.key,
    this.subtitle,
    this.actions = const [],
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(title, style: AppText.display),
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: archivo(size: 15, color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Exercises with their set counts, cut short after [max] lines.
class ExerciseLines extends StatelessWidget {
  const ExerciseLines({super.key, required this.lines, this.max = 4});
  final List<(int, String)> lines;
  final int max;

  @override
  Widget build(BuildContext context) {
    final style = archivo(size: 14, height: 1.3, color: AppColors.textBody);
    // Never hides a single line behind "and 1 more", which takes the same room.
    final shown = lines.length <= max + 1 ? lines.length : max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (count, name) in lines.take(shown))
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '$count',
                    style: AppText.numeral(17, color: AppColors.textSecondary),
                  ),
                ),
                Expanded(child: Text(name, style: style)),
              ],
            ),
          ),
        if (shown < lines.length)
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Text(
              'and ${lines.length - shown} more',
              style: style.copyWith(color: AppColors.textSecondary),
            ),
          ),
      ],
    );
  }
}

/// The search box above a list of exercises.
class ExerciseSearchField extends StatelessWidget {
  const ExerciseSearchField({super.key, required this.onChanged});
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(
        hintText: 'Search exercises',
        prefixIcon: Icon(Icons.search_rounded, color: AppColors.textSecondary),
        fillColor: AppColors.card,
      ),
    );
  }
}

/// One row of filter chips that scrolls sideways. Tapping the chosen one again
/// clears it.
class FilterRow<T> extends StatelessWidget {
  const FilterRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });
  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final MapEntry(key: value, value: label) in options.entries)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(
                showCheckmark: false,
                label: Text(label),
                labelStyle: archivo(
                  size: 14,
                  weight: 600,
                  color: selected == value
                      ? AppColors.onAccent
                      : AppColors.textPrimary,
                ),
                selected: selected == value,
                onSelected: (on) => onChanged(on ? value : null),
              ),
            ),
        ],
      ),
    );
  }
}

/// Time since [start], ticking once a second.
class ElapsedClock extends StatefulWidget {
  const ElapsedClock({super.key, required this.start, required this.style});
  final DateTime start;
  final TextStyle style;

  @override
  State<ElapsedClock> createState() => _ElapsedClockState();
}

class _ElapsedClockState extends State<ElapsedClock> {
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
    return Text(
      formatElapsed(widget.start, DateTime.now()),
      style: widget.style,
    );
  }
}

/// One plate per set, loaded on a bar: green when done, yellow for the set
/// being worked on, grey for the rest. The bar fills the remaining width.
class PlateRail extends StatelessWidget {
  const PlateRail({
    super.key,
    required this.total,
    required this.done,
    this.height = 26,
    this.showBar = true,
    this.showCurrent = true,
    this.decorative = false,
  });

  final int total;
  final int done;
  final double height;
  final bool showBar;

  /// Marks the next set in yellow. Off for an exercise that isn't being worked
  /// on, so only one place on a screen says "now".
  final bool showCurrent;

  /// Hides the rail from screen readers, for when text beside it already
  /// says the count, or it's only ornament.
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: decorative ? null : '$done of $total sets done',
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Each plate and its gap. A long row packs its plates closer, so
          // there's always one per set.
          final room = math.min(_maxPlatesWidth, constraints.maxWidth);
          final pitch = total == 0 ? 12.0 : math.min(12.0, room / total);
          return Row(
            mainAxisSize: showBar ? MainAxisSize.max : MainAxisSize.min,
            children: [
              for (var i = 0; i < total; i++)
                Container(
                  width: pitch * 2 / 3,
                  height: height,
                  margin: EdgeInsets.only(right: pitch / 3),
                  decoration: BoxDecoration(
                    color: i < done
                        ? AppColors.done
                        : i == done && showCurrent
                        ? AppColors.accent
                        : AppColors.rail,
                    borderRadius: const BorderRadius.all(AppRadii.plate),
                  ),
                ),
              if (showBar)
                Expanded(
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.rail,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  static const _maxPlatesWidth = 144.0;
}

/// A row in a stack of cards: the group's outer corners are large and its
/// inner corners small, as on the Train and Progress tabs.
class GroupedTile extends StatelessWidget {
  const GroupedTile({
    super.key,
    required this.index,
    required this.count,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final int index;
  final int count;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    const large = AppRadii.card;
    const small = Radius.circular(6);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: index == 0 ? large : small,
        bottom: index == count - 1 ? large : small,
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: index == count - 1 ? 0 : 2),
      child: Material(
        color: AppColors.card,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DefaultTextStyle.merge(
                          style: archivo(
                            size: 16,
                            weight: 650,
                            color: AppColors.textPrimary,
                          ),
                          child: title,
                        ),
                        if (subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: DefaultTextStyle.merge(
                              style: AppText.meta,
                              child: subtitle!,
                            ),
                          ),
                      ],
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Says that a number includes the rough weight given to pin sets.
class PinEstimateNote extends StatelessWidget {
  const PinEstimateNote({super.key, required this.incrementLb});
  final int incrementLb;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline,
          size: 16,
          color: AppColors.textSecondary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Pin sets are estimated at $incrementLb lb per pin. Actual stack '
            'weights vary by machine, so volume is approximate.',
            style: archivo(
              size: 12,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.trailing, this.action});
  final String text;
  final String? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        action == null ? 20 : 16,
        12,
        action == null ? 6 : 0,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: action == null ? 28 : 48),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(text, style: AppText.sectionLabel),
              ),
            ),
            if (trailing != null) Text(trailing!, style: AppText.meta),
            ?action,
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 32, 32, listBottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              title,
              style: archivo(size: 20, weight: 700),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: archivo(
                size: 15,
                height: 1.45,
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? message,
  required String action,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: message == null ? null : Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: destructive ? AppColors.danger : AppColors.accent,
          ),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Asks for a single line of text, such as a name.
Future<String?> promptForText(
  BuildContext context, {
  required String title,
  String initial = '',
  String action = 'Save',
}) {
  return showDialog<String>(
    context: context,
    builder: (context) =>
        _TextPrompt(title: title, initial: initial, action: action),
  );
}

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.initial,
    required this.action,
  });
  final String title;
  final String initial;
  final String action;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}
