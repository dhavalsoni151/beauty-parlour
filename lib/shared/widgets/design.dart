import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The building blocks every screen uses. See docs/DESIGN.md; debug builds show
/// them all in Settings under Design Preview.

extension LargeText on BuildContext {
  /// Whether the phone's text is so large that things side by side no longer
  /// leave room for whole words.
  bool get hasLargeText => MediaQuery.textScalerOf(this).scale(10) >= 14;
}

/// Buttons of equal width next to each other, or under each other when the
/// text is large.
class ButtonRow extends StatelessWidget {
  final List<Widget> children;
  const ButtonRow(this.children, {super.key});

  @override
  Widget build(BuildContext context) => context.hasLargeText
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpace.s,
          children: children,
        )
      : Row(
          spacing: AppSpace.s,
          children: [for (final child in children) Expanded(child: child)],
        );
}

/// A figure with something beside it, which goes under it when the text is
/// large.
class BesideOrBelow extends StatelessWidget {
  final Widget main;
  final Widget other;
  const BesideOrBelow(this.main, this.other, {super.key});

  @override
  Widget build(BuildContext context) => context.hasLargeText
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpace.xs,
          children: [main, other],
        )
      : Row(
          spacing: AppSpace.s,
          children: [Expanded(child: main), other],
        );
}

/// The one figure a screen is about. It shrinks to stay on one line, so no
/// amount is ever read wrong.
class MainAmount extends StatelessWidget {
  final String text;
  final Color? color;
  const MainAmount(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        heightFactor: 1,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(text, style: context.text.amount.copyWith(color: color)),
        ),
      );
}

/// Keeps a screen easy to read on a tablet or a phone on its side, where rows
/// would otherwise stretch from edge to edge.
class PageWidth extends StatelessWidget {
  final Widget child;
  const PageWidth(this.child, {super.key});

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: context.colors.background,
        child: Center(
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: child),
        ),
      );
}

/// A card with a thin line around it. With [divided], a line also
/// separates its children, which then supply their own padding.
class AppCard extends StatelessWidget {
  final List<Widget> children;
  final EdgeInsets? padding;
  final bool divided;
  final VoidCallback? onTap;

  /// The one shown beside a list.
  final bool isSelected;

  const AppCard({
    super.key,
    required this.children,
    this.padding,
    this.divided = false,
    this.onTap,
    this.isSelected = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: padding ?? (divided ? EdgeInsets.zero : const EdgeInsets.all(AppSpace.l)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (divided && i > 0) const Divider(),
            // Screen readers read each row by itself, not the whole card as one.
            Semantics(container: divided && onTap == null, child: child),
          ],
        ],
      ),
    );
    return Material(
      color: isSelected ? context.brandTint : context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.medium),
        side: BorderSide(color: isSelected ? context.brandColor : context.colors.divider),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// One line of a list: what it is, more about it, and a value or action.
class AppRow extends StatelessWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const AppRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final below = trailing != null && context.hasLargeText;
    return InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.m),
            child: Row(
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: AppSpace.m)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: context.text.row),
                      if (subtitle != null) Text(subtitle!, style: context.text.label),
                      if (below) trailing!,
                    ],
                  ),
                ),
                if (trailing != null && !below) ...[const SizedBox(width: AppSpace.s), trailing!],
                if (onTap != null)
                  Icon(Icons.chevron_right_rounded, size: 20, color: context.colors.textSecondary),
              ],
            ),
          ),
        ),
      );
  }
}

/// A label on the left and its amount or value on the right.
class ValueRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;

  /// For the total under the other rows.
  final bool isTotal;

  const ValueRow(this.label, this.value, {super.key, this.color, this.isTotal = false});

  @override
  Widget build(BuildContext context) {
    final name = Text(label, style: isTotal ? context.text.heading : context.text.body);
    final amount = Text(
      value,
      textAlign: TextAlign.end,
      style: (isTotal ? context.text.heading : context.text.row).copyWith(color: color),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
      child: context.hasLargeText
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [name, amount],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: name),
                const SizedBox(width: AppSpace.m),
                Expanded(flex: 2, child: amount),
              ],
            ),
    );
  }
}

/// A few small figures side by side.
class Figures extends StatelessWidget {
  final List<(String label, String value)> items;

  /// Colours a figure by its position, such as a pending amount.
  final Map<int, Color> colors;

  const Figures(this.items, {super.key, this.colors = const {}});

  @override
  Widget build(BuildContext context) => context.hasLargeText
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, (label, value)) in items.indexed)
              ValueRow(label, value, color: colors[i]),
          ],
        )
      : Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, (label, value)) in items.indexed) ...[
            if (i > 0) const SizedBox(width: AppSpace.s),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.label),
                  Text(value, style: context.text.row.copyWith(color: colors[i])),
                ],
              ),
            ),
          ],
        ],
      );
}

/// A status in words with an icon, so it can be read without colour.
class StatusLabel extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color color;

  const StatusLabel(this.text, this.icon, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: AppSpace.xs),
          Flexible(child: Text(text, style: context.text.labelStrong.copyWith(color: color))),
        ],
      );
}

enum NoticeTone {
  info(Icons.info_outline_rounded),
  success(Icons.check_circle_rounded),
  warning(Icons.schedule_rounded),
  problem(Icons.warning_amber_rounded);

  const NoticeTone(this.icon);
  final IconData icon;

  /// The colour of the text and what is behind it.
  (Color text, Color background) of(AppColors colors) => switch (this) {
        info => (colors.textSecondary, colors.fill),
        success => (colors.success, colors.successTint),
        warning => (colors.warning, colors.warningTint),
        problem => (colors.error, colors.errorTint),
      };
}

/// Something to know or act on, such as an allergy or a balance.
class Notice extends StatelessWidget {
  final String text;
  final NoticeTone tone;
  final Widget? action;

  /// False inside a card, where it fills the card from side to side.
  final bool rounded;

  const Notice(
    this.text, {
    super.key,
    this.tone = NoticeTone.info,
    this.action,
    this.rounded = true,
  });

  @override
  Widget build(BuildContext context) {
    final (color, background) = tone.of(context.colors);
    return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.m),
        decoration: BoxDecoration(
          color: background,
          borderRadius: rounded ? BorderRadius.circular(AppRadius.medium) : null,
        ),
        child: Row(
          children: [
            Icon(tone.icon, size: 20, color: color),
            const SizedBox(width: AppSpace.s),
            Expanded(
              child: Text(
                text,
                style: tone == NoticeTone.info
                    ? context.text.body
                    : context.text.body.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
            ?action,
          ],
        ),
      );
  }
}

/// Up to two initials of a name in a grey circle.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final double radius;

  const InitialsAvatar(this.name, {super.key, this.radius = 20});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CircleAvatar(
          radius: radius,
          backgroundColor: context.colors.fill,
          child: Text(
            name
                .trim()
                .split(RegExp(r'\s+'))
                .take(2)
                .map((w) => w.characters.firstOrNull ?? '')
                .join()
                .toUpperCase(),
            textScaler: TextScaler.noScaling,
            style: (radius > 24 ? context.text.title : context.text.row)
                .copyWith(color: context.colors.textSecondary),
          ),
        ),
      );
}

/// Keeps the main action, and the figure it is about, at the bottom of the
/// screen. Used as a [Scaffold.bottomNavigationBar].
class BottomActionBar extends StatelessWidget {
  final String? label;
  final String? value;
  final Widget button;

  const BottomActionBar({super.key, this.label, this.value, required this.button});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.surface,
          border: Border(top: BorderSide(color: context.colors.divider)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: AppSpace.xs),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.m, AppSpace.l, AppSpace.m),
            child: value == null
                ? SizedBox(width: double.infinity, child: button)
                : context.hasLargeText
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [_figure(context), const SizedBox(height: AppSpace.s), button],
                      )
                    : Row(
                        children: [
                          Expanded(child: _figure(context)),
                          const SizedBox(width: AppSpace.m),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              heightFactor: 1,
                              child: button,
                            ),
                          ),
                        ],
                      ),
          ),
        ),
      );

  Widget _figure(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) Text(label!, style: context.text.label),
          Text(value!, style: context.text.title),
        ],
      );
}

/// A bottom sheet with a title, as tall as it needs, that scrolls when it does
/// not fit and stays above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, {required String title, required WidgetBuilder builder}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, 0, AppSpace.l, AppSpace.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: context.text.title),
              const SizedBox(height: AppSpace.l),
              builder(sheet),
            ],
          ),
        ),
      ),
    );
