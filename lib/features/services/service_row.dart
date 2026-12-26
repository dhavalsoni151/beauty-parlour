import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/models/customer_models.dart';
import '../../core/providers/category_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/service_dialog.dart';

/// Marks something that is switched off.
const inactiveLabel =
    StatusLabel('Inactive', Icons.visibility_off_rounded, AppColors.textSecondary);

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
        ? messenger.say('"$name" is no longer offered', undo: undo)
        : messenger.say('"$name" is offered again');
  }
  return done;
}

/// Asks, then runs [delete] and says it is done. [what] is such as "service".
Future<bool> confirmDelete(
  BuildContext context, {
  required String what,
  required String name,
  required Future<void> Function() delete,
}) async {
  final confirmed = await ConfirmDialog.show(
    context,
    title: 'Delete "$name"?',
    message: 'This cannot be undone.',
    confirmLabel: 'Delete',
    confirmColor: AppColors.error,
  );
  if (!confirmed || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final deleted = await trySave(context, delete,
      failure: 'The $what could not be deleted. Please try again.');
  if (deleted) messenger.say('"$name" deleted');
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
    final group = [
      if (showGroup) ...[s.categoryName ?? '', s.serviceTypeName ?? ''],
      if (s.durationMinutes != null) '${s.durationMinutes} minutes',
    ].where((t) => t.isNotEmpty).join(', ');
    void edit() => showServiceDialog(context, existing: s);
    return Material(
      color: selected ?? false ? context.brandTint : AppColors.surface,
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
                    Text(s.name, style: AppText.row),
                    if (group.isNotEmpty) Text(group, style: AppText.label),
                    if (!s.isActive) inactiveLabel,
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.s),
              Text(AppFormatters.formatCurrency(s.defaultPrice), style: AppText.row),
              if (selected != null)
                const SizedBox(width: AppSpace.m, height: 48)
              else ...[
                IconButton(
                  icon: Icon(s.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                      color: s.isFavorite ? context.brandColor : AppColors.textSecondary, size: 22),
                  tooltip: s.isFavorite ? 'Remove from favourites' : 'Add to favourites',
                  onPressed: () => trySave(context, () => provider.toggleFavorite(s)),
                ),
                PopupMenuButton<void>(
              tooltip: 'More for ${s.name}',
                  itemBuilder: (_) => [
                    PopupMenuItem(onTap: edit, child: const Text('Edit')),
                    PopupMenuItem(
                      onTap: () => switchActive(context,
                          name: s.name,
                          isActive: s.isActive,
                          toggle: () => provider.toggleActive(s),
                          undo: () => provider.toggleActive(s.copyWith(isActive: false))),
                      child: Text(s.isActive ? 'Deactivate' : 'Activate'),
                    ),
                    PopupMenuItem(
                      onTap: () => confirmDelete(context,
                          what: 'service', name: s.name, delete: () => provider.deleteService(s)),
                      child: const Text('Delete'),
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
