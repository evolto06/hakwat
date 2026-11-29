import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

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
    final elapsed = DateTime.now().difference(widget.start);
    // A workout left open for days would read like 727:06:10, so it shows
    // the day it started instead.
    return Text(
      elapsed > const Duration(hours: 24)
          ? DateFormat.MMMd().format(widget.start.toLocal())
          : formatClock(elapsed),
      style: widget.style,
    );
  }
}

/// Toolbar height for tabs, which carry the larger [TabTitle].
const tabToolbarHeight = 68.0;

/// One plate per set, loaded on a bar: green when done, yellow for the set
/// being worked on, grey for the rest. The bar fills the remaining width.
class PlateRail extends StatelessWidget {
  const PlateRail({
    super.key,
    required this.total,
    required this.done,
    this.height = 26,
    this.showBar = true,
    this.decorative = false,
  });

  final int total;
  final int done;
  final double height;
  final bool showBar;

  /// Hides the rail from screen readers, for when text beside it already
  /// says the count, or it's only ornament.
  final bool decorative;

  @override
  Widget build(BuildContext context) {
    // Past a dozen plates the row runs out of room; the count says the rest.
    final shown = total.clamp(0, 12);
    return Semantics(
      label: decorative ? null : '$done of $total sets done',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: showBar ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (var i = 0; i < shown; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 8,
                height: height,
                decoration: BoxDecoration(
                  color: i < done
                      ? AppColors.done
                      : i == done
                      ? AppColors.accent
                      : AppColors.rail,
                  borderRadius: const BorderRadius.all(AppRadii.plate),
                ),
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
      ),
    );
  }
}

/// A row in a stack of cards: the group's outer corners are large and its
/// inner corners small, as on the Routines and Statistics tabs.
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
  const SectionHeader(this.text, {super.key, this.trailing});
  final String text;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(text, style: AppText.sectionLabel)),
          if (trailing != null) Text(trailing!, style: AppText.meta),
        ],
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
  });

  final IconData icon;
  final String title;
  final String message;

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
