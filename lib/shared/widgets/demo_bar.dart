import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../core/services/demo_mode.dart';
import '../../core/theme/app_theme.dart';
import 'app_widgets.dart';

/// Starts the demo, or goes back to the parlour's own records.
void showDemo(GoRouter router, bool isDemo) {
  router.go('/splash');
  demoMode.value = isDemo;
}

/// In the demo, puts a bar over every screen that says so and leaves it.
class DemoFrame extends StatelessWidget {
  final VoidCallback onLeave;
  final Widget child;
  const DemoFrame({super.key, required this.onLeave, required this.child});

  @override
  Widget build(BuildContext context) {
    if (!demoMode.value) return child;
    return Column(
      children: [
        Material(
          color: context.colors.warningTint,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpace.l, right: AppSpace.s),
              child: Row(
                children: [
                  Expanded(
                    child: Text(tr('Demo with made-up records'),
                        style: context.text.labelStrong.copyWith(color: context.colors.warning)),
                  ),
                  TextButton(
                    onPressed: onLeave,
                    style: TextButton.styleFrom(foregroundColor: context.colors.warning),
                    child: Text(tr('Leave Demo')),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          // A page hides whatever is behind it from screen readers. This keeps
          // that to the pages, so the bar can still be reached.
          child: Semantics(
            container: true,
            explicitChildNodes: true,
            child: MediaQuery.removePadding(context: context, removeTop: true, child: child),
          ),
        ),
      ],
    );
  }
}

/// Shown instead of Backup & Restore, so a demo backup never replaces real
/// records.
class NoBackupInDemo extends StatelessWidget {
  const NoBackupInDemo({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Backup & Restore'))),
        body: EmptyState(
          title: tr('Not in the Demo'),
          subtitle: tr('Leave the demo to back up or restore your own records.'),
          icon: Icons.cloud_off_rounded,
        ),
      );
}
