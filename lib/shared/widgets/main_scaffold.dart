import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import 'design.dart';

/// The screens in the bottom bar. New Visit is between the second and third.
enum _Tab {
  home('Home', Icons.home_rounded, '/'),
  appointments('Bookings', Icons.event_rounded, '/appointments'),
  reports('Reports', Icons.bar_chart_rounded, '/reports'),
  customers('Customers', Icons.people_rounded, '/customers');

  const _Tab(this._label, this.icon, this.route);
  final String _label;
  String get label => tr(_label);
  final IconData icon;
  final String route;
}

/// The bottom bar around the main screens. Reports is in the More menu, unless
/// appointments are switched off and leave room for it.
class MainScaffold extends StatelessWidget {
  final Widget child;
  const MainScaffold({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final second = context.shows(AppFeature.appointments) ? _Tab.appointments : _Tab.reports;
    final isHome = location == _Tab.home.route;

    Widget item(_Tab tab) => _NavItem(
          icon: tab.icon,
          label: tab.label,
          selected: location == tab.route,
          onTap: () => context.go(tab.route),
        );

    // Back on another tab returns to Home first, and only then leaves the app.
    return PopScope(
      canPop: isHome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go(_Tab.home.route);
      },
      child: Scaffold(
        body: child,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border(top: BorderSide(color: context.colors.divider)),
          ),
          child: SafeArea(
            child: Row(
              children: [
                item(_Tab.home),
                item(second),
                _NavItem(
                  icon: Icons.add_rounded,
                  label: tr('New Visit'),
                  isMain: true,
                  onTap: () => context.push('/new-visit'),
                ),
                item(_Tab.customers),
                _NavItem(
                  icon: Icons.menu_rounded,
                  label: tr('More'),
                  // Reports was opened from this menu.
                  selected: location == _Tab.reports.route && second != _Tab.reports,
                  onTap: () => _showMoreMenu(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      // As tall as it needs, and it scrolls on a small phone.
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.large)),
      ),
      builder: (sheet) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: sheet.colors.divider,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(child: Text(tr('More'), style: sheet.text.title)),
                if (sheet.shows(AppFeature.expenses))
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(sheet);
                      context.push('/expense/new');
                    },
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: Text(tr('Add Expense')),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _buildMenuGrid(sheet),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuGrid(BuildContext context) {
    final items = [
      (tr('Services'), Icons.spa_rounded, '/categories'),
      if (context.shows(AppFeature.packages))
        (tr('Packages'), Icons.card_giftcard_rounded, '/packages'),
      if (context.shows(AppFeature.prepaid))
        (tr('Prepaid'), Icons.confirmation_number_rounded, '/prepaid'),
      if (context.shows(AppFeature.products))
        (tr('Products'), Icons.inventory_2_rounded, '/products'),
      if (context.shows(AppFeature.staff))
        (tr('Staff'), Icons.badge_rounded, '/staff'),
      if (context.shows(AppFeature.coupons))
        (tr('Coupons'), Icons.local_offer_rounded, '/coupons'),
      if (context.shows(AppFeature.appointments) && context.shows(AppFeature.bridal))
        (tr('Bridal'), Icons.celebration_rounded, '/bridal-bookings'),
      if (context.shows(AppFeature.appointments))
        (_Tab.reports.label, _Tab.reports.icon, _Tab.reports.route),
      if (context.shows(AppFeature.reminders))
        (tr('Reminders'), Icons.notifications_active_rounded, '/reminders'),
      if (context.shows(AppFeature.expenses))
        (tr('Expenses'), Icons.receipt_long_rounded, '/expenses'),
      (tr('Pending'), Icons.pending_actions_rounded, '/pending-payments'),
      if (context.shows(AppFeature.cashClosing))
        (tr('Cash Closing'), Icons.point_of_sale_rounded, '/cash-closing'),
      (tr('Settings'), Icons.settings_rounded, '/settings'),
      (tr('Backup'), Icons.cloud_upload_rounded, '/backup-restore'),
    ];
    return GridView(
      shrinkWrap: true,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        // Room for the icon and two lines of text, whatever the text size.
        mainAxisExtent: 60 + MediaQuery.textScalerOf(context).scale(34),
      ),
      physics: const NeverScrollableScrollPhysics(),
      children: [for (final (label, icon, route) in items) _buildMenuCard(context, label, icon, route)],
    );
  }

  Widget _buildMenuCard(BuildContext context, String label, IconData icon, String route) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
      onTap: () {
        Navigator.pop(context);
        // Reports is one of the main screens, so it keeps the bottom bar.
        route == _Tab.reports.route ? context.go(route) : context.push(route);
      },
      children: [
        Icon(icon, color: context.colors.textPrimary, size: 24),
        const SizedBox(height: 8),
        Text(
          label,
          style: context.text.labelStrong.copyWith(color: context.colors.textPrimary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;

  /// The main action, filled with the brand colour.
  final bool isMain;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    this.selected = false,
    this.isMain = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected || isMain ? context.brandColor : context.colors.textSecondary;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkResponse(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 52,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isMain
                        ? color
                        : selected
                            ? context.brandTint
                            : null,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                  ),
                  child: Icon(icon, size: 24, color: isMain ? context.onBrandColor : color),
                ),
                const SizedBox(height: AppSpace.xs),
                // Five labels share the width, so large text is made to fit.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15),
                    style: (selected || isMain ? context.text.labelStrong : context.text.label)
                        .copyWith(color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
