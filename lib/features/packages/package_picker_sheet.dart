import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/package_models.dart';
import '../../core/providers/package_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

/// Shows every package valid (active + within its start/expiry date range)
/// for [date] and lets the user pick one. Re-validates the pick before
/// returning it, per the "validate again when selecting" business rule.
/// Returns `null` if the user cancels, no valid packages exist, or they could
/// not be loaded.
Future<Package?> showPackagePickerSheet(BuildContext context, String date) async {
  final provider = context.read<PackageProvider>();
  var packages = <Package>[];
  final loaded = await trySave(
      context, () async => packages = await provider.getValidPackagesForDate(date),
      failure: tr('The packages could not be loaded. Please try again.'));
  if (!loaded || !context.mounted) return null;

  if (packages.isEmpty) {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('No Packages Available')),
        content: Text(
          tr('There are no active packages valid for '
          '{dateTime}.', {'dateTime': AppFormatters.formatDate(DateTime.tryParse(date) ?? DateTime.now())}),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
    return null;
  }

  return showModalBottomSheet<Package>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
    ),
    builder: (ctx) {
      return DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(
                      color: ctx.colors.divider,
                      borderRadius: BorderRadius.circular(AppRadius.small),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(tr('Select Package'),
                  style: ctx.text.title),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    itemCount: packages.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (ctx, i) => _PackageTile(
                      package: packages[i],
                      onTap: () => Navigator.pop(ctx, packages[i]),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}

class _PackageTile extends StatelessWidget {
  final Package package;
  final VoidCallback onTap;
  const _PackageTile({required this.package, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final start = DateTime.tryParse(package.startDate);
    final expiry = DateTime.tryParse(package.expiryDate);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.medium),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.brandTint.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(AppRadius.medium),
          border: Border.all(color: context.brandColor.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(package.name,
              style: context.text.heading),
            if (package.description != null && package.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(package.description!,
                style: context.text.label),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text(AppFormatters.formatCurrency(package.normalTotal),
                  style: context.text.body.copyWith(decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_rounded, size: 14, color: context.colors.textSecondary),
                const SizedBox(width: 8),
                Text(AppFormatters.formatCurrency(package.packagePrice),
                  style: context.text.heading.copyWith(color: context.brandColor)),
              ],
            ),
            const SizedBox(height: 4),
            Text('${tr('Save {discount}', {'discount': AppFormatters.formatCurrency(package.discount)})} · '
                '${package.services.length == 1 ? tr('1 service') : tr('{count} services', {'count': package.services.length})}',
              style: context.text.labelStrong.copyWith(color: context.colors.success)),
            if (start != null && expiry != null) ...[
              const SizedBox(height: 4),
              Text(
                tr('Valid: {start} to {expiry}',
                    {'start': AppFormatters.formatDate(start), 'expiry': AppFormatters.formatDate(expiry)}),
                style: context.text.label,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
