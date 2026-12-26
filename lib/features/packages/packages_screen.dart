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
import '../services/service_row.dart';
import '../../shared/widgets/design.dart';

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
          if (provider.isLoading && provider.packages.isEmpty) {
            return const LoadingRows();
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
            separatorBuilder: (_, __) => const SizedBox(height: 12),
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
    const money = AppFormatters.formatCurrency;
    void edit() => context.push('/package/${package.id}/edit');
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.s, AppSpace.xs, AppSpace.m),
      onTap: edit,
      children: [
        Row(
          children: [
            Expanded(child: Text(package.name, style: AppText.heading)),
            Text(money(package.packagePrice), style: AppText.heading),
            PopupMenuButton<void>(
              tooltip: 'More for ${package.name}',
              itemBuilder: (_) => [
                PopupMenuItem(onTap: edit, child: const Text('Edit')),
                PopupMenuItem(onTap: () => _share(context), child: const Text('Share on WhatsApp')),
                PopupMenuItem(
                  onTap: () {
                    final provider = context.read<PackageProvider>();
                    switchActive(context,
                        name: package.name,
                        isActive: package.isActive,
                        toggle: () => provider.toggleActive(package),
                        undo: () => provider.toggleActive(package.copyWith(isActive: false)));
                  },
                  child: Text(package.isActive ? 'Deactivate' : 'Activate'),
                ),
                PopupMenuItem(onTap: () => _delete(context), child: const Text('Delete')),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(right: AppSpace.m),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if ((package.description ?? '').isNotEmpty)
                Text(package.description!, style: AppText.body),
              Text(package.services.map((s) => s.serviceNameSnapshot).join(', '),
                  style: AppText.body),
              if (package.discount > 0)
                Text('Saves ${money(package.discount)} on ${money(package.normalTotal)}',
                    style: AppText.label),
              if (start != null && expiry != null)
                Text('Valid ${AppFormatters.formatDate(start)} to ${AppFormatters.formatDate(expiry)}',
                    style: AppText.label),
              const SizedBox(height: AppSpace.xs),
              if (!package.isActive)
                inactiveLabel
              else if (expiry != null && expiry.isBefore(DateUtils.dateOnly(DateTime.now())))
                const StatusLabel('Expired', Icons.event_busy_rounded, AppColors.warning)
              else
                const StatusLabel('Active', Icons.check_circle_rounded, AppColors.success),
              if (!package.priceMatchesServices) ...[
                const SizedBox(height: AppSpace.s),
                Notice(
                  'Bills charge ${money(package.servicesTotal)}, the total of its '
                  'service amounts. Edit the package to correct this.',
                  tone: NoticeTone.problem,
                ),
              ],
            ],
          ),
        ),
      ],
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

  Future<void> _delete(BuildContext context) {
    final provider = context.read<PackageProvider>();
    return confirmDelete(context,
        what: 'package', name: package.name, delete: () => provider.deletePackage(package));
  }
}
