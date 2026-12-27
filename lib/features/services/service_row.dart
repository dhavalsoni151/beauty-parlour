import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/customer_models.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_dialog.dart';

/// Marks something that is switched off.
class InactiveLabel extends StatelessWidget {
  const InactiveLabel({super.key});

  @override
  Widget build(BuildContext context) =>
      StatusLabel(tr('Inactive'), Icons.visibility_off_rounded, context.colors.textSecondary);
}

/// Runs [toggle] and says so. [undo] is offered when it was switched off, by
/// mistake perhaps. [isActive] is how it was before.
Future<bool> switchActive(
  BuildContext context, {
  required String name,
  required bool isActive,
  required Future<void> Function() toggle,
  required Future<void> Function() undo,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final done = await trySave(context, toggle);
  if (done) {
    isActive
        ? messenger.say(tr('"{name}" is no longer offered', {'name': name}), undo: undo)
        : messenger.say(tr('"{name}" is offered again', {'name': name}));
  }
  return done;
}

/// Asks, then runs [delete] and says it is done, or shows [failure].
Future<bool> confirmDelete(
  BuildContext context, {
  required String failure,
  required String name,
  required Future<void> Function() delete,
}) async {
  final confirmed = await ConfirmDialog.show(
    context,
    title: tr('Delete "{name}"?', {'name': name}),
    message: tr('This cannot be undone.'),
    confirmLabel: tr('Delete'),
    confirmColor: context.colors.error,
  );
  if (!confirmed || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await trySave(context, delete,
      failure: failure);
  if (deleted) messenger.say(tr('"{name}" deleted', {'name': name}));
  return deleted;
}

/// One service of the parlour. Tapping it edits it, or selects it when
/// [selected] isn't null.
class ServiceRow extends StatelessWidget {
  final Service service;

  /// False under a heading that already says it.
  final bool showGroup;
  final bool? selected;
  final VoidCallback? onSelect;

  const ServiceRow(this.service,
      {super.key, this.showGroup = true, this.selected, this.onSelect});

  @override
  Widget build(BuildContext context) {
    final provider = context.read<ServiceProvider>();
    final s = service;
    final hasProducts = context.shows(AppFeature.products);
    final group = [
      if (showGroup) ...[s.categoryName ?? '', s.serviceTypeName ?? ''],
      if (s.durationMinutes != null) tr('{durationMinutes} minutes',
          {'durationMinutes': s.durationMinutes}),
    ].where((t) => t.isNotEmpty).join(', ');
    void edit() => showServiceDialog(context, existing: s);
    return Material(
      color: selected ?? false ? context.brandTint : context.colors.surface,
      child: InkWell(
        onTap: onSelect ?? edit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.xs, AppSpace.xs, AppSpace.xs),
          child: Row(
            children: [
              if (selected != null)
                Checkbox(value: selected, onChanged: (_) => onSelect?.call()),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: context.text.row),
                    if (group.isNotEmpty) Text(group, style: context.text.label),
                    if (!s.isActive) const InactiveLabel(),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Text(AppFormatters.formatCurrency(s.defaultPrice), style: context.text.row),
              if (selected != null)
                const SizedBox(width: AppSpace.m, height: 48)
              else ...[
                IconButton(
                  icon: Icon(s.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                      color: s.isFavorite ? context.brandColor : context.colors.textSecondary, size: 22),
                  tooltip: s.isFavorite ? tr('Remove from favourites') : tr('Add to favourites'),
                  onPressed: () => trySave(context, () => provider.toggleFavorite(s)),
                ),
                PopupMenuButton<void>(
              tooltip: tr('More for {s}', {'s': s.name}),
                  itemBuilder: (_) => [
                    PopupMenuItem(onTap: edit, child: Text(tr('Edit'))),
                    if (hasProducts)
                      PopupMenuItem(
                        onTap: () => context.push('/service/${s.id}/products'),
                        child: Text(tr('Products Used')),
                      ),
                    PopupMenuItem(
                      onTap: () => switchActive(context,
                          name: s.name,
                          isActive: s.isActive,
                          toggle: () => provider.toggleActive(s),
                          undo: () => provider.toggleActive(s.copyWith(isActive: false))),
                      child: Text(s.isActive ? tr('Deactivate') : tr('Activate')),
                    ),
                    PopupMenuItem(
                      onTap: () => confirmDelete(context,
                          failure: tr('The service could not be deleted. Please try again.'), name: s.name, delete: () => provider.deleteService(s)),
                      child: Text(tr('Delete')),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
