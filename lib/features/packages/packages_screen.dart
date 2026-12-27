import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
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
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(tr('Packages'))),
      body: Consumer<PackageProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.packages.isEmpty) {
            return const LoadingRows();
          }
          if (provider.loadFailed) return LoadError(onRetry: provider.retry);
          final packages = provider.packages;
          if (packages.isEmpty) {
            return EmptyState(
              title: tr('No Packages Yet'),
              subtitle: tr('Sell several services together at a special price.'),
              icon: Icons.card_giftcard_rounded,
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
        label: Text(tr('Add Package')),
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
            Expanded(child: Text(package.name, style: context.text.heading)),
            Text(money(package.packagePrice), style: context.text.heading),
            PopupMenuButton<void>(
              tooltip: tr('More for {package}', {'package': package.name}),
              itemBuilder: (_) => [
                PopupMenuItem(onTap: edit, child: Text(tr('Edit'))),
                PopupMenuItem(onTap: () => _share(context), child: Text(tr('Share on WhatsApp'))),
                PopupMenuItem(
                  onTap: () {
                    final provider = context.read<PackageProvider>();
                    switchActive(context,
                        name: package.name,
                        isActive: package.isActive,
                        toggle: () => provider.toggleActive(package),
                        undo: () => provider.toggleActive(package.copyWith(isActive: false)));
                  },
                  child: Text(package.isActive ? tr('Deactivate') : tr('Activate')),
                ),
                PopupMenuItem(onTap: () => _delete(context), child: Text(tr('Delete'))),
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
                Text(package.description!, style: context.text.body),
              Text(package.services.map((s) => s.serviceNameSnapshot).join(', '),
                  style: context.text.body),
              if (package.discount > 0)
                Text(tr('Saves {discount} on {normalTotal}',
                    {'discount': money(package.discount), 'normalTotal': money(package.normalTotal)}),
                    style: context.text.label),
              if (start != null && expiry != null)
                Text(tr('Valid {start} to {expiry}',
                    {'start': AppFormatters.formatDate(start), 'expiry': AppFormatters.formatDate(expiry)}),
                    style: context.text.label),
              const SizedBox(height: AppSpace.xs),
              if (!package.isActive)
                const InactiveLabel()
              else if (expiry != null && expiry.isBefore(DateUtils.dateOnly(DateTime.now())))
                StatusLabel(tr('Expired'), Icons.event_busy_rounded, context.colors.warning)
              else
                StatusLabel(tr('Active'), Icons.check_circle_rounded, context.colors.success),
              if (!package.priceMatchesServices) ...[
                const SizedBox(height: AppSpace.s),
                Notice(
                  tr('Bills charge {servicesTotal}, the total of its '
                  'service amounts. Edit the package to correct this.', {'servicesTotal': money(package.servicesTotal)}),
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
      title: tr('Share Package'),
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
    buffer.writeln(tr('Included services:'));
    for (final s in package.services) {
      buffer.writeln('• ${s.serviceNameSnapshot} — ${AppFormatters.formatCurrency(s.packageServiceAmount)}');
    }
    buffer.writeln();
    buffer.writeln(tr('Actual Price: {normalTotal}',
        {'normalTotal': AppFormatters.formatCurrency(package.normalTotal)}));
    buffer.writeln(tr('Package Price: {packagePrice}',
        {'packagePrice': AppFormatters.formatCurrency(package.packagePrice)}));
    buffer.writeln(tr('You Save: {discount}',
        {'discount': AppFormatters.formatCurrency(package.discount)}));
    final expiry = DateTime.tryParse(package.expiryDate);
    if (expiry != null) {
      buffer.writeln(tr('Valid till: {expiry}', {'expiry': AppFormatters.formatDate(expiry)}));
    }
    return buffer.toString().trim();
  }

  Future<void> _delete(BuildContext context) {
    final provider = context.read<PackageProvider>();
    return confirmDelete(context,
        failure: tr('The package could not be deleted. Please try again.'), name: package.name, delete: () => provider.deletePackage(package));
  }
}
