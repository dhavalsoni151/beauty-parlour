import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/models/package_models.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/utils/whatsapp_share.dart';
import '../../shared/widgets/load_and_save.dart';

class PackagesScreen extends StatefulWidget {
  const PackagesScreen({super.key});

  @override
  State<PackagesScreen> createState() => _PackagesScreenState();
}

class _PackagesScreenState extends State<PackagesScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PackageProvider>().loadPackages();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Packages')),
      body: Consumer<PackageProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final packages = provider.packages;
          if (packages.isEmpty) {
            return EmptyState(
              title: 'No Packages Yet',
              subtitle: 'Bundle multiple services at a special price',
              icon: Icons.card_giftcard_rounded,
              actionLabel: 'Add Package',
              onAction: () => context.push('/package/new'),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
            itemCount: packages.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) => _PackageCard(package: packages[i]),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/package/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Package'),
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  final Package package;
  const _PackageCard({required this.package});

  @override
  Widget build(BuildContext context) {
    final start = DateTime.tryParse(package.startDate);
    final expiry = DateTime.tryParse(package.expiryDate);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(package.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                ),
                _StatusChip(isActive: package.isActive),
              ],
            ),
            if (package.description != null && package.description!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(package.description!,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
            const SizedBox(height: 8),
            Text('${package.services.length} service${package.services.length == 1 ? '' : 's'}',
              style: const TextStyle(fontSize: 12, color: AppColors.textHint)),
            const SizedBox(height: 8),
            Row(
              children: [
                Text(AppFormatters.formatCurrency(package.normalTotal),
                  style: const TextStyle(fontSize: 13, color: AppColors.textHint, decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 8),
                Text(AppFormatters.formatCurrency(package.packagePrice),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primary)),
                const Spacer(),
                Text('Save ${AppFormatters.formatCurrency(package.discount)}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.success)),
              ],
            ),
            if (!package.priceMatchesServices) ...[
              const SizedBox(height: 4),
              Text(
                'Bills charge ${AppFormatters.formatCurrency(package.servicesTotal)}, the total of its '
                'service amounts. Edit the package to correct this.',
                style: const TextStyle(fontSize: 12, color: AppColors.error),
              ),
            ],
            if (start != null && expiry != null) ...[
              const SizedBox(height: 6),
              Text('Valid: ${AppFormatters.formatDate(start)} to ${AppFormatters.formatDate(expiry)}',
                style: const TextStyle(fontSize: 11, color: AppColors.textHint)),
            ],
            const Divider(height: 20),
            Row(
              children: [
                TextButton.icon(
                  onPressed: () => context.push('/package/${package.id}/edit'),
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('Edit'),
                ),
                TextButton.icon(
                  onPressed: () {
                    final provider = context.read<PackageProvider>();
                    trySave(context, () => provider.toggleActive(package));
                  },
                  icon: Icon(package.isActive ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 16),
                  label: Text(package.isActive ? 'Deactivate' : 'Activate'),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.share_rounded, color: AppColors.primary, size: 20),
                  tooltip: 'Share on WhatsApp',
                  onPressed: () => _share(context),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: AppColors.error, size: 20),
                  onPressed: () => _delete(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final String parlourName = context.read<SettingsProvider>().parlourName;
    final message = _buildShareMessage(parlourName);
    await WhatsAppShare.previewAndSend(
      context,
      title: 'Share Package',
      message: message,
      subject: package.name,
    );
  }

  /// Builds the WhatsApp message for this package, including the individual
  /// services, the actual (normal) price and the discounted package price.
  String _buildShareMessage(String parlourName) {
    final buffer = StringBuffer();
    if (parlourName.isNotEmpty) {
      buffer.writeln('*$parlourName*');
    }
    buffer.writeln('*${package.name}*');
    if (package.description != null && package.description!.isNotEmpty) {
      buffer.writeln(package.description);
    }
    buffer.writeln();
    buffer.writeln('Included services:');
    for (final s in package.services) {
      buffer.writeln('• ${s.serviceNameSnapshot} — ${AppFormatters.formatCurrency(s.packageServiceAmount)}');
    }
    buffer.writeln();
    buffer.writeln('Actual Price: ${AppFormatters.formatCurrency(package.normalTotal)}');
    buffer.writeln('Package Price: ${AppFormatters.formatCurrency(package.packagePrice)}');
    buffer.writeln('You Save: ${AppFormatters.formatCurrency(package.discount)}');
    final expiry = DateTime.tryParse(package.expiryDate);
    if (expiry != null) {
      buffer.writeln('Valid till: ${AppFormatters.formatDate(expiry)}');
    }
    return buffer.toString().trim();
  }

  Future<void> _delete(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Package?'),
        content: Text('Are you sure you want to delete "${package.name}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<PackageProvider>();
    await trySave(context, () => provider.deletePackage(package),
        failure: 'The package could not be deleted. Please try again.');
  }
}

class _StatusChip extends StatelessWidget {
  final bool isActive;
  const _StatusChip({required this.isActive});

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.success : AppColors.textHint;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(isActive ? 'Active' : 'Inactive',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
    );
  }
}
