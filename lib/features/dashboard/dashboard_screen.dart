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
import '../settings/backup_reminder_card.dart';
import '../visits/unfinished_bill.dart';
import 'due_expenses_card.dart';
import 'first_steps_card.dart';

/// Today at a glance: money collected, what needs attention, and today's
/// appointments. Charts and longer periods are in Reports.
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
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Your Data Was Updated')),
        content: SingleChildScrollView(
          child: Text(report.buildSummary(),
              style: ctx.text.body.copyWith(color: ctx.colors.textPrimary)),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK')),
        ],
      ),
    );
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
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.l, AppSpace.l, AppSpace.l, AppSpace.xl),
            children: [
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
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _content(DashboardProvider home) => [
        const BackupReminderCard(),
        FirstStepsCard(onOpen: _open),
        _TodayCard(stats: home.todayStats),
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Needs attention')),
        const SizedBox(height: AppSpace.s),
        ValueListenableBuilder(
          valueListenable: UnfinishedBill.current,
          builder: (context, unfinished, _) => unfinished == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.m),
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
        ),
        AppCard(
          divided: true,
          children: [
            _AttentionRow(
              icon: Icons.schedule_rounded,
              color: context.colors.error,
              title: tr('Pending payments'),
              count: home.pendingBills,
              detail: home.pendingBills == 1 ? tr('1 bill') : tr('{pendingBills} bills',
                  {'pendingBills': home.pendingBills}),
              none: tr('Every bill is paid'),
              value: AppFormatters.formatCurrency(home.pendingTotal),
              onTap: () => _open('/pending-payments'),
            ),
            if (context.shows(AppFeature.reminders))
              _AttentionRow(
                icon: Icons.chat_rounded,
                color: context.colors.textSecondary,
                title: tr('Customers to contact'),
                count: home.toContact,
                detail: [
                  if (home.dueCount > 0) tr('{dueCount} due', {'dueCount': home.dueCount}),
                  if (home.birthdayCount > 0)
                    home.birthdayCount == 1 ? tr('1 birthday') : tr('{birthdayCount} birthdays',
                        {'birthdayCount': home.birthdayCount}),
                  if (home.monthlyCount > 0) tr('{monthlyCount} came a month ago',
                      {'monthlyCount': home.monthlyCount}),
                ].join(', '),
                none: tr('No one right now'),
                value: '${home.toContact}',
                onTap: () => _open('/contact-customers'),
              ),
            if (context.shows(AppFeature.products) && home.products > 0)
              _AttentionRow(
                icon: Icons.inventory_2_rounded,
                color: context.colors.warning,
                title: tr('Products running low'),
                count: home.lowProducts,
                detail: tr('Time to buy more'),
                none: tr('Enough of everything'),
                value: '${home.lowProducts}',
                onTap: () => _open('/products'),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.xl),
        if (context.shows(AppFeature.expenses)) DueExpensesCard(loadedWith: home.todayStats),
        if (context.shows(AppFeature.appointments)) _Appointments(onOpen: _open),
      ];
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

class _TodayCard extends StatelessWidget {
  final Map<String, dynamic> stats;
  const _TodayCard({required this.stats});

  @override
  Widget build(BuildContext context) {
    String money(String key) =>
        AppFormatters.formatCurrency((stats[key] as num? ?? 0).toDouble());
    return AppCard(
      divided: true,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Collected today'), style: context.text.body),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(money('collected'), style: context.text.amount),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Figures(
            [
              (tr('Visits'), '${stats['visit_count'] ?? 0}'),
              if (context.shows(AppFeature.expenses)) ...[
                (tr('Expenses'), money('total_expenses')),
                (tr('Profit'), money('profit')),
              ],
            ],
            colors: {if ((stats['profit'] as num? ?? 0) < 0) 2: context.colors.error},
          ),
        ),
      ],
    );
  }
}

/// Stays when there is nothing to do, so its screen can always be opened.
class _AttentionRow extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final int count;
  final String detail;
  final String none;
  final String value;
  final VoidCallback onTap;

  const _AttentionRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.count,
    required this.detail,
    required this.none,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => AppRow(
        leading: count == 0
            ? Icon(Icons.check_circle_outline_rounded, color: context.colors.success)
            : Icon(icon, color: color),
        title: title,
        subtitle: count == 0 ? none : detail,
        trailing: count == 0 ? null : Text(value, style: context.text.row),
        onTap: onTap,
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
