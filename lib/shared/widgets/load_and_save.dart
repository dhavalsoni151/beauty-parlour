import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import 'app_widgets.dart';
import 'design.dart';

/// Shown in place of data that could not be loaded.
class LoadError extends StatelessWidget {
  final VoidCallback onRetry;
  const LoadError({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
        title: tr('Could Not Load'),
        subtitle: tr('Something went wrong while loading. Your data has not been changed.'),
        icon: Icons.error_outline_rounded,
        actionLabel: tr('Retry'),
        onAction: onRetry,
      );
}

/// The same for one card among others.
class RetryRow extends StatelessWidget {
  final VoidCallback onRetry;
  const RetryRow({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
              child: Text(tr('Could not load.'), style: context.text.body)),
          TextButton(onPressed: onRetry, child: Text(tr('Retry'))),
        ],
      );
}

/// Grey rows where a list is about to appear. Nothing shows during the first
/// moment, so quick loading doesn't flicker.
class LoadingRows extends StatelessWidget {
  final int count;
  const LoadingRows({super.key, this.count = 6});

  @override
  Widget build(BuildContext context) => Semantics(
        label: tr('Loading'),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 400),
          curve: const Interval(0.5, 1),
          builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
          child: ListView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppSpace.l),
            children: [
              AppCard(divided: true, children: [
                for (var i = 0; i < count; i++)
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.l),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _bar(context, i.isEven ? 0.5 : 0.65),
                        const SizedBox(height: AppSpace.s),
                        _bar(context, i.isEven ? 0.35 : 0.25),
                      ],
                    ),
                  ),
              ]),
            ],
          ),
        ),
      );

  Widget _bar(BuildContext context, double width) => FractionallySizedBox(
        widthFactor: width,
        child: Container(
          height: 12,
          decoration: BoxDecoration(
            color: context.colors.fill,
            borderRadius: BorderRadius.circular(AppRadius.small),
          ),
        ),
      );
}

/// Loading and failure state for a screen that loads its own data.
mixin LoadsData<T extends StatefulWidget> on State<T> {
  bool isLoading = true;
  bool loadFailed = false;
  bool _hasLoaded = false;

  /// Whether there is something to show. It stays true while refreshing, so
  /// the old content stays on the screen until the new has arrived.
  bool get isReady => !loadFailed && (_hasLoaded || !isLoading);

  late Future<void> Function() _fetch;

  /// Runs [fetch], then rebuilds. A failure is shown by [whenLoaded], and its
  /// Retry button runs [fetch] again. With [keepOld] false, what was shown is
  /// for something else, such as another day, and is hidden meanwhile.
  Future<void> loadData(Future<void> Function() fetch, {bool keepOld = true}) async {
    _fetch = fetch;
    if (!keepOld) _hasLoaded = false;
    setState(() {
      isLoading = true;
      loadFailed = false;
    });
    var failed = false;
    try {
      await fetch();
    } catch (e) {
      // Leaving the screen while it loads also ends here; nothing is shown.
      if (mounted) debugPrint('Loading $T failed: $e');
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      isLoading = false;
      loadFailed = failed;
      _hasLoaded = !failed;
    });
  }

  void retryLoad() => loadData(_fetch);

  /// Saves, says [done] and shows what changed. A failure is shown instead.
  Future<void> saveAndReload(
      Future<void> Function() save, String done, Future<void> Function() fetch) async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await trySave(context, save)) return;
    feelSaved();
    messenger.say(done);
    if (mounted) await loadData(fetch);
  }

  /// Placeholder rows, the error with Retry, or what [builder] returns.
  Widget whenLoaded(Widget Function() builder) {
    final (state, child) = loadFailed
        ? ('failed', LoadError(onRetry: retryLoad))
        : !isReady
            ? ('loading', const LoadingRows())
            : ('ready', builder());
    // Only a change of state fades, not each rebuild. Flutter shortens every
    // animation to almost nothing when the phone's animations are off.
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 150),
      // What was there goes at once: two copies of a form can't be shown.
      layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
      child: KeyedSubtree(key: ValueKey(state), child: child),
    );
  }
}

/// The app's short messages. A new one replaces the one before it, so they
/// never queue up.
extension ShortMessages on ScaffoldMessengerState {
  /// Shows [text]. With [undo], a button takes back what was just done.
  void say(String text, {Future<void> Function()? undo}) {
    clearSnackBars();
    showSnackBar(SnackBar(
      content: Text(text),
      persist: false,
      duration: Duration(seconds: undo == null ? 4 : 7),
      action: undo == null
          ? null
          : SnackBarAction(
              label: tr('Undo'),
              onPressed: () async {
                try {
                  await undo();
                } catch (e) {
                  debugPrint('Undo failed: $e');
                  if (mounted) say(tr('That could not be undone. Please try again.'));
                }
              },
            ),
    ));
  }
}

void showMessage(BuildContext context, String text, {Future<void> Function()? undo}) =>
    ScaffoldMessenger.of(context).say(text, undo: undo);

/// A gentle vibration once something important is saved, such as a payment.
/// The phone's own touch vibration setting decides whether it is felt.
void feelSaved() => HapticFeedback.mediumImpact();

/// Runs [save] and returns whether it worked. A failure is shown to the user:
/// the exact reason if there is one meant for them, otherwise [failure].
/// Whatever was typed stays on the screen.
Future<bool> trySave(
  BuildContext context,
  Future<void> Function() save, {
  String? failure,
}) async {
  try {
    await save();
    return true;
  } catch (e) {
    if (e is! UserMessageException) debugPrint('Saving failed: $e');
    if (!context.mounted) return false;
    final message = e is UserMessageException ? e.message : failure ?? tr('Your changes could not be saved. Please try again.');
    // A snack bar would be hidden behind an open dialog or bottom sheet.
    if (ModalRoute.of(context) is PopupRoute) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(message),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } else {
      showMessage(context, message);
    }
    return false;
  }
}

/// The confirm button of a dialog that saves something. It ignores taps while
/// saving, and closes the dialog only when [onSave] worked.
class DialogSaveButton extends StatefulWidget {
  final String label;

  /// Returns false when the form isn't valid, so nothing was saved.
  final Future<bool> Function() onSave;

  /// What the dialog returns once saved.
  final Object? result;
  const DialogSaveButton({super.key, required this.label, required this.onSave, this.result});

  @override
  State<DialogSaveButton> createState() => _DialogSaveButtonState();
}

class _DialogSaveButtonState extends State<DialogSaveButton> {
  bool _isSaving = false;

  Future<void> _save() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    var saved = false;
    await trySave(context, () async => saved = await widget.onSave());
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, widget.result);
    } else {
      setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ElevatedButton(onPressed: _isSaving ? null : _save, child: Text(widget.label));
}
