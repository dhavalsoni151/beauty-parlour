import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/database/daos/settings_dao.dart';
import '../../core/database/migration_mapping.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/appointment_models.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/brand_logo.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/restored_records.dart';
import '../reminders/birthdays_card.dart';
import '../reminders/reminder_cards.dart';
import '../reports/report_widgets.dart';
import '../reports/sales_target_card.dart';
import '../reports/sales_trend_chart.dart';
import '../settings/backup_reminder_card.dart';
import '../visits/unfinished_bill.dart';
import 'due_expenses_card.dart';
import 'first_steps_card.dart';
import 'home_cards.dart';

/// The parlour at a glance: shortcuts, today, the latest visits, appointments,
/// customers to contact and this month. Longer periods are in Reports.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _load();
      _checkMigrationReport();
    });
  }

  Future<void> _load() async {
    if (!mounted) return;
    await Future.wait([
      context.read<DashboardProvider>().loadDashboard(),
      context.read<AppointmentProvider>().loadUpcomingAppointments(),
      UnfinishedBill.load(),
    ]);
  }

  Future<void> _open(String route) async {
    await context.push(route);
    await _load();
  }

  /// If a legacy-data migration ran on this launch, a report was stored under
  /// the `pending_migration_report` settings key. Show it once, then clear it.
  Future<void> _checkMigrationReport() async {
    final dao = SettingsDao();
    final raw = await dao.getSetting('pending_migration_report');
    if (raw == null || raw.isEmpty) return;
    await dao.deleteSetting('pending_migration_report');
    if (!mounted) return;
    MigrationReport report;
    try {
      report = MigrationReport.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    await showRestoredRecords(context, tr('Your Data Was Updated'), report);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<DashboardProvider>();
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: context.brandColor,
          onRefresh: _load,
          // Not a lazy list: its cards would load again each time they scroll in.
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
                AppSpace.l, AppSpace.l, AppSpace.l, AppSpace.xl),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const _Header(),
              const SizedBox(height: AppSpace.l),
              _SearchBox(onTap: () => _open('/search')),
              const SizedBox(height: AppSpace.l),
              if (home.loadFailed)
                LoadError(onRetry: home.retry)
              else if (!home.hasLoaded)
                const LoadingRows()
              else
                ..._content(home),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(DashboardProvider home) {
    const gap = SizedBox(height: AppSpace.xl);
    const small = SizedBox(height: AppSpace.s);
    return [
      const BackupReminderCard(),
      FirstStepsCard(onOpen: _open),
      _unfinishedBill(),
      if (context.shows(AppFeature.expenses)) DueExpensesCard(loadedWith: home.todayStats),
      QuickActions(onOpen: _open),
      gap,
      SectionHeader(title: tr('Today')),
      small,
      TodayFigures(
        stats: home.todayStats,
        pendingBills: home.pendingBills,
        pendingTotal: home.pendingTotal,
        onPending: () => _open('/pending-payments'),
      ),
      if (context.shows(AppFeature.products) && home.lowProducts > 0) ...[
        const SizedBox(height: AppSpace.m),
        AppCard(
          divided: true,
          children: [
            AppRow(
              leading: Icon(Icons.inventory_2_rounded, color: context.colors.warning),
              title: tr('Products running low'),
              subtitle: tr('Time to buy more'),
              trailing: Text('${home.lowProducts}', style: context.text.row),
              onTap: () => _open('/products'),
            ),
          ],
        ),
      ],
      gap,
      SectionHeader(title: tr('Last {count} Visits', {'count': DashboardProvider.recentVisitCount})),
      small,
      RecentVisits(visits: home.recentVisits, onOpen: _open),
      gap,
      if (context.shows(AppFeature.appointments)) ...[_Appointments(onOpen: _open), gap],
      if (context.shows(AppFeature.reminders)) ...[
        CustomerRemindersCard(loadedWith: home.todayStats),
        const SizedBox(height: AppSpace.m),
        MonthlyRemindersCard(loadedWith: home.todayStats),
        const SizedBox(height: AppSpace.m),
        BirthdaysCard(loadedWith: home.todayStats),
        gap,
      ],
      SectionHeader(title: tr('This Month')),
      small,
      if (home.salesTrend.isNotEmpty) ...[
        SalesTrendChart(data: home.salesTrend, range: home.month),
        const SizedBox(height: AppSpace.m),
      ],
      SalesTargetCard(sales: (home.monthStats['net_sales'] as num? ?? 0).toDouble()),
      const SizedBox(height: AppSpace.m),
      MonthFigures(stats: home.monthStats),
      if (home.topServices.isNotEmpty) ...[
        gap,
        SectionHeader(title: tr('Top Services This Month')),
        small,
        BarList([
          for (final s in home.topServices)
            (
              name: '${s['name']}',
              value: AppFormatters.formatCurrency((s['revenue'] as num? ?? 0).toDouble()),
              amount: (s['revenue'] as num? ?? 0).toDouble(),
              detail: s['visits'] == 1
                  ? tr('1 visit')
                  : tr('{visits} visits', {'visits': s['visits'] ?? 0}),
              onTap: null,
            ),
        ]),
      ],
      if (context.shows(AppFeature.packages)) ...[
        gap,
        SectionHeader(title: tr('Packages This Month')),
        small,
        PackageFigures(stats: home.monthPackageStats),
      ],
      if (home.paymentBreakdown.isNotEmpty) ...[
        gap,
        SectionHeader(title: tr('How Customers Paid This Month')),
        small,
        PaymentMethodBars(home.paymentBreakdown),
      ],
    ];
  }

  Widget _unfinishedBill() => ValueListenableBuilder(
        valueListenable: UnfinishedBill.current,
        builder: (context, unfinished, _) => unfinished == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.l),
                child: AppCard(
                  divided: true,
                  children: [
                    AppRow(
                      leading: Icon(Icons.edit_note_rounded, color: context.colors.warning),
                      title: tr('Unfinished bill'),
                      subtitle: unfinished.summary,
                      onTap: () => _open('/new-visit?continue=true'),
                    ),
                  ],
                ),
              ),
      );
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final brand = context.watch<SettingsProvider>().brand;
    return Row(
      children: [
        if (brand.hasLogo) ...[
          SizedBox.square(dimension: 48, child: BrandLogo(brand: brand, iconSize: 32)),
          const SizedBox(width: AppSpace.m),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(brand.name, style: context.text.title, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(AppFormatters.formatWeekdayDate(DateTime.now()), style: context.text.body),
            ],
          ),
        ),
      ],
    );
  }
}

/// Looks like a search box; typing starts on the search screen.
class _SearchBox extends StatelessWidget {
  final VoidCallback onTap;
  const _SearchBox({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: Material(
          color: context.colors.fill,
          borderRadius: BorderRadius.circular(AppRadius.medium),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.l, vertical: AppSpace.m),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, size: 24, color: context.colors.textSecondary),
                  const SizedBox(width: AppSpace.s),
                  Expanded(
                    child: Text(tr('Search customers, bills and services'), style: context.text.body),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

/// Today's appointments still to be completed, or the next ones after today.
class _Appointments extends StatelessWidget {
  final Future<void> Function(String route) onOpen;
  const _Appointments({required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppointmentProvider>();
    final today = isoDate(DateTime.now());
    final all = provider.upcomingAppointments;
    final todays = all.where((a) => a.appointmentDate == today).toList();
    final isToday = todays.isNotEmpty || all.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: isToday ? tr("Today's appointments") : tr('Next appointments'),
          action: tr('See all'),
          onAction: () => context.go('/appointments'),
        ),
        const SizedBox(height: AppSpace.s),
        if (provider.loadFailed)
          AppCard(children: [RetryRow(onRetry: provider.retry)])
        else if (all.isEmpty)
          AppCard(children: [Text(tr('No appointments to come.'), style: context.text.body)])
        else
          AppCard(
            divided: true,
            children: [
              for (final a in isToday ? todays : all.take(3)) _row(context, a, isToday),
            ],
          ),
      ],
    );
  }

  Widget _row(BuildContext context, Appointment a, bool isToday) {
    final more = a.services.length - 1;
    final service = more > 0 ? tr('{service} +{more} more',
        {'service': a.serviceNameSnapshot, 'more': more}) : a.serviceNameSnapshot;
    return AppRow(
      leading: Text(
        isToday ? a.startTime : AppFormatters.formatDayMonth(DateTime.parse(a.appointmentDate)),
        style: context.text.row,
      ),
      title: a.customerName ?? tr('Customer #{customerId}', {'customerId': a.customerId}),
      subtitle: isToday ? service : '${a.startTime}, $service',
      onTap: () => onOpen('/appointment/${a.id}'),
    );
  }
}
