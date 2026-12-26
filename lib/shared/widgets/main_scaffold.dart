import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/models/app_feature.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import 'design.dart';

class MainScaffold extends StatelessWidget {
  final Widget child;
  const MainScaffold({super.key, required this.child});

  int _locationToIndex(String location) {
    if (location.startsWith('/customers')) return 1;
    if (location.startsWith('/reports')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final currentIndex = _locationToIndex(location);

    return Scaffold(
      body: child,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: SafeArea(
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                _NavItem(icon: Icons.home_rounded, label: 'Home', index: 0,
                  selected: currentIndex == 0, onTap: () => context.go('/')),
                _NavItem(icon: Icons.people_rounded, label: 'Customers', index: 1,
                  selected: currentIndex == 1, onTap: () => context.go('/customers')),
                // New Visit FAB-style center button
                Expanded(
                  child: GestureDetector(
                    onTap: () => context.push('/new-visit'),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(AppRadius.medium),
                          ),
                          child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 4),
                        Text('New Visit',
                          style: AppText.labelStrong.copyWith(color: AppColors.primary)),
                      ],
                    ),
                  ),
                ),
                _NavItem(icon: Icons.bar_chart_rounded, label: 'Reports', index: 3,
                  selected: currentIndex == 3, onTap: () => context.go('/reports')),
                _MoreNavItem(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final int index;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.index,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? AppColors.primaryContainer : Colors.transparent,
                borderRadius: BorderRadius.circular(AppRadius.medium),
              ),
              child: Icon(icon,
                size: 24,
                color: selected ? AppColors.primary : AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(label,
              style: AppText.label.copyWith(fontWeight: selected ? FontWeight.w600 : FontWeight.normal, color: selected ? AppColors.primary : AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _MoreNavItem extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _showMoreMenu(context),
        behavior: HitTestBehavior.opaque,
        child: const Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Icon(Icons.grid_view_rounded, size: 24, color: AppColors.textSecondary),
            ),
            SizedBox(height: 4),
            Text('More', style: AppText.label),
          ],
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
      backgroundColor: Colors.white,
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
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(AppRadius.small),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text('More', style: AppText.title),
            const SizedBox(height: 16),
            _buildMenuGrid(sheet),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuGrid(BuildContext context) {
    final items = [
      ('Services', Icons.spa_rounded, '/categories'),
      if (context.shows(AppFeature.packages))
        ('Packages', Icons.card_giftcard_rounded, '/packages'),
      if (context.shows(AppFeature.coupons))
        ('Coupons', Icons.local_offer_rounded, '/coupons'),
      if (context.shows(AppFeature.appointments))
        ('Appointments', Icons.event_rounded, '/appointments'),
      if (context.shows(AppFeature.reminders))
        ('Reminders', Icons.notifications_active_rounded, '/reminders'),
      if (context.shows(AppFeature.expenses))
        ('Expenses', Icons.receipt_long_rounded, '/expenses'),
      ('Pending', Icons.pending_actions_rounded, '/pending-payments'),
      if (context.shows(AppFeature.cashClosing))
        ('Cash Closing', Icons.point_of_sale_rounded, '/cash-closing'),
      ('Settings', Icons.settings_rounded, '/settings'),
      ('Backup', Icons.cloud_upload_rounded, '/backup-restore'),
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
        context.push(route);
      },
      children: [
        Icon(icon, color: AppColors.textPrimary, size: 24),
        const SizedBox(height: 8),
        Text(
          label,
          style: AppText.labelStrong.copyWith(color: AppColors.textPrimary),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
