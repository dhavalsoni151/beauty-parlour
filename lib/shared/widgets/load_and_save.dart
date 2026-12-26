import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/theme/app_theme.dart';
import 'app_widgets.dart';

/// Shown in place of data that could not be loaded.
class LoadError extends StatelessWidget {
  final VoidCallback onRetry;
  const LoadError({super.key, required this.onRetry});

  @override
  Widget build(BuildContext context) => EmptyState(
        title: 'Could Not Load',
        subtitle: 'Something went wrong while loading. Your data has not been changed.',
        icon: Icons.error_outline_rounded,
        actionLabel: 'Retry',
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
          const Expanded(
              child: Text('Could not load.', style: TextStyle(color: AppColors.textSecondary))),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      );
}

/// Loading and failure state for a screen that loads its own data.
mixin LoadsData<T extends StatefulWidget> on State<T> {
  bool isLoading = true;
  bool loadFailed = false;
  late Future<void> Function() _fetch;

  /// Runs [fetch], then rebuilds. A failure is shown by [whenLoaded], and its
  /// Retry button runs [fetch] again.
  Future<void> loadData(Future<void> Function() fetch) async {
    _fetch = fetch;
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
    });
  }

  void retryLoad() => loadData(_fetch);

  /// The loading indicator, the error with Retry, or what [builder] returns.
  Widget whenLoaded(Widget Function() builder) {
    if (isLoading) return const Center(child: CircularProgressIndicator());
    if (loadFailed) return LoadError(onRetry: retryLoad);
    return builder();
  }
}

/// Runs [save] and returns whether it worked. A failure is shown to the user:
/// the exact reason if there is one meant for them, otherwise [failure].
/// Whatever was typed stays on the screen.
Future<bool> trySave(
  BuildContext context,
  Future<void> Function() save, {
  String failure = 'Your changes could not be saved. Please try again.',
}) async {
  try {
    await save();
    return true;
  } catch (e) {
    if (e is! UserMessageException) debugPrint('Saving failed: $e');
    if (!context.mounted) return false;
    final message = e is UserMessageException ? e.message : failure;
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
