import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/models/app_feature.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/reminder_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/database/daos/appointment_dao.dart';
import '../../core/database/daos/reminder_dao.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

class CustomerProfileScreen extends StatefulWidget {
  final int customerId;
  const CustomerProfileScreen({super.key, required this.customerId});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen>
    with LoadsData {
  Customer? _customer;
  Map<String, dynamic>? _stats;
  List<Visit> _visits = [];
  Map<int, List<String>> _serviceNames = {};
  bool _showAllVisits = false;
  List<Reminder> _reminders = [];
  Customer? _referrer;
  int _referred = 0;
  int _missed = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() => loadData(_fetch);

  Future<void> _fetch() async {
    final customers = context.read<CustomerProvider>();
    final visits = context.read<VisitProvider>();
    _customer = await customers.getCustomer(widget.customerId);
    final referredBy = _customer?.referredBy;
    _referrer = referredBy == null ? null : await customers.getCustomer(referredBy);
    _referred = await customers.countReferred(widget.customerId);
    _missed = (await AppointmentDao().getMissedCounts())[widget.customerId] ?? 0;
    _stats = await customers.getCustomerStats(widget.customerId);
    _visits = await visits.getVisitsForCustomer(widget.customerId);
    _serviceNames = await visits.getServiceNames(widget.customerId);
    _reminders = await ReminderDao().getForCustomer(widget.customerId);
  }

  /// Opens another screen, and shows what changed there.
  Future<void> _open(String location) async {
    await context.push(location);
    if (mounted) await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final customer = _customer;
    if (isLoading || loadFailed || customer == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Customer')),
        body: whenLoaded(() => const EmptyState(
              title: 'Customer Not Found',
              subtitle: 'They may have been removed.',
              icon: Icons.person_off_rounded,
            )),
      );
    }

    final id = widget.customerId;
    final lastVisit = _stats?['last_visit'] as String?;
    final pending = (_stats?['total_pending'] as num? ?? 0).toDouble();
    const gap = SizedBox(height: AppSpace.xl);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customer'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => _open('/customer/$id/edit'),
            tooltip: 'Edit customer',
          ),
          if (customer.isActive)
            PopupMenuButton<void>(
              itemBuilder: (_) => [
                PopupMenuItem(onTap: _deactivate, child: const Text('Deactivate Customer')),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpace.l),
        children: [
          Row(
            children: [
              InitialsAvatar(customer.name, radius: 28),
              const SizedBox(width: AppSpace.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(customer.name, style: AppText.title),
                    if ((customer.phone ?? '').isNotEmpty)
                      Text(customer.phone!, style: AppText.body),
                    Text(
                      lastVisit == null
                          ? 'No visits yet'
                          : 'Last visit ${AppFormatters.formatDate(DateTime.parse(lastVisit))}',
                      style: AppText.label,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          if (!customer.isActive) ...[
            Notice(
              'This customer is inactive and hidden from lists.',
              action: TextButton(onPressed: _reactivate, child: const Text('Reactivate')),
            ),
            const SizedBox(height: AppSpace.l),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _QuickAction(Icons.call_outlined, 'Call', _call),
              _QuickAction(Icons.chat_outlined, 'WhatsApp', _openWhatsApp),
              if (context.shows(AppFeature.appointments))
                _QuickAction(Icons.event_outlined, 'Book',
                    () => _open('/appointment/new?customerId=$id')),
              if (lastVisit != null)
                _QuickAction(Icons.replay_rounded, 'Repeat',
                    () => _open('/new-visit?customerId=$id&repeat=true')),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          _buildSummary(customer, pending),
          if (_details.isNotEmpty) ...[
            gap,
            const SectionHeader(title: 'Details'),
            const SizedBox(height: AppSpace.s),
            AppCard(children: [
              for (final (label, value) in _details) ValueRow(label, value),
            ]),
          ],
          gap,
          const SectionHeader(title: 'Visits'),
          const SizedBox(height: AppSpace.s),
          _buildVisits(),
          if (_reminders.isNotEmpty) ...[
            gap,
            const SectionHeader(title: 'Reminder History'),
            const SizedBox(height: AppSpace.s),
            AppCard(divided: true, children: [
              for (final r in _reminders)
                AppRow(
                  title: r.status.label,
                  subtitle: r.reason ?? 'Reminder',
                  trailing: Text(AppFormatters.formatDate(DateTime.parse(r.reminderDate)),
                      style: AppText.label),
                ),
            ]),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        button: ElevatedButton.icon(
          onPressed: () => _open('/new-visit?customerId=$id'),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: const Text('New Visit'),
        ),
      ),
    );
  }

  Widget _buildSummary(Customer customer, double pending) => AppCard(divided: true, children: [
        if (pending > 0)
          Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Still to pay', style: AppText.body),
                      Text(AppFormatters.formatCurrency(pending),
                          style: AppText.title.copyWith(color: AppColors.error)),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.m),
                OutlinedButton(onPressed: _receive, child: const Text('Receive')),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Figures([
            ('Visits', '${_stats?['total_visits'] ?? 0}'),
            ('Billed', AppFormatters.formatCurrency((_stats?['total_billed'] as num? ?? 0).toDouble())),
            ('Paid', AppFormatters.formatCurrency((_stats?['total_paid'] as num? ?? 0).toDouble())),
          ]),
        ),
        if (customer.allergies != null)
          Notice('Allergies: ${customer.allergies}', tone: NoticeTone.problem, rounded: false),
        if (_missed > 0)
          Notice('Missed $_missed ${_missed == 1 ? 'appointment' : 'appointments'}',
              tone: NoticeTone.warning, rounded: false),
      ]);

  Widget _buildVisits() {
    if (_visits.isEmpty) {
      return const EmptyState(
        title: 'No Visits Yet',
        subtitle: 'Start a new visit for this customer',
        icon: Icons.spa_rounded,
      );
    }
    final shown = _showAllVisits ? _visits : _visits.take(_firstVisits).toList();
    return AppCard(divided: true, children: [
      for (final v in shown) _visitRow(v, () => _open('/visit/${v.id}')),
      if (shown.length < _visits.length)
        TextButton(
          onPressed: () => setState(() => _showAllVisits = true),
          child: Text('Show All ${_visits.length} Visits'),
        ),
    ]);
  }

  static const _firstVisits = 10;

  Widget _visitRow(Visit v, VoidCallback onTap, {bool showPending = false}) => AppRow(
        title: AppFormatters.formatDate(DateTime.parse(v.visitDate)),
        subtitle: (_serviceNames[v.id] ?? const []).join(', '),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(AppFormatters.formatCurrency(showPending ? v.pendingAmount : v.finalTotal),
                style: AppText.row),
            PaymentStatusBadge(status: v.paymentStatus),
          ],
        ),
        onTap: onTap,
      );

  /// A payment belongs to one bill, so with several unpaid bills it asks which.
  Future<void> _receive() async {
    final unpaid = [
      for (final v in _visits.reversed)
        if (!v.isCancelled && v.pendingAmount > 0) v,
    ];
    final bill = unpaid.length == 1
        ? unpaid.single
        : await showAppSheet<Visit>(
            context,
            title: 'Which bill is being paid?',
            builder: (sheet) => AppCard(divided: true, children: [
              for (final v in unpaid)
                _visitRow(v, () => Navigator.pop(sheet, v), showPending: true),
            ]),
          );
    if (bill == null || !mounted) return;
    if (await showReceivePaymentDialog(context, bill) && mounted) await _loadData();
  }

  Future<void> _call() => _contact((phone) async =>
      await PhoneService().dial(phone) ? null : 'This device cannot make calls.');

  Future<void> _openWhatsApp() => _contact((phone) async {
        final number = PhoneService.whatsAppNumber(phone);
        if (number == null) {
          return '$phone is not a full phone number. Edit the customer to correct it.';
        }
        return await PhoneService().openWhatsApp(number)
            ? null
            : 'WhatsApp is not installed on this phone.';
      });

  /// Runs [open] with the customer's phone number, and shows the message it
  /// returns when it didn't work.
  Future<void> _contact(Future<String?> Function(String phone) open) async {
    final messenger = ScaffoldMessenger.of(context);
    final phone = _customer!.phone ?? '';
    String? problem;
    if (phone.isEmpty) {
      problem = '${_customer!.name} has no phone number. Edit the customer to add one.';
    } else {
      try {
        problem = await open(phone);
      } catch (e) {
        debugPrint('Contacting a customer failed: $e');
        problem = 'That did not work. Please try again.';
      }
    }
    if (problem != null) messenger.showSnackBar(SnackBar(content: Text(problem)));
  }

  List<(String, String)> get _details => [
        if (_customer!.skinType != null) ('Skin type', _customer!.skinType!),
        if (_customer!.hairFormula != null) ('Hair colour formula', _customer!.hairFormula!),
        if (_customer!.preferences != null) ('Preferences', _customer!.preferences!),
        if ((_customer!.notes ?? '').isNotEmpty) ('Notes', _customer!.notes!),
        if (_customer!.birthDate != null)
          ('Birthday', AppFormatters.formatBirthDate(_customer!.birthDate)),
        if (_referrer != null) ('Referred by', _referrer!.name),
        if (_referred > 0) ('Referred', _referred == 1 ? '1 customer' : '$_referred customers'),
      ];

  Future<void> _deactivate() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: 'Deactivate Customer',
      message: 'This hides the customer from lists. Their history is kept, '
          'and you can bring them back.',
      confirmLabel: 'Deactivate',
      confirmColor: AppColors.error,
    );
    if (!confirmed || !mounted) return;
    final provider = context.read<CustomerProvider>();
    final saved = await trySave(context, () => provider.setActive(widget.customerId, false),
        failure: 'The customer could not be deactivated. Please try again.');
    if (saved && mounted) await _loadData();
  }

  Future<void> _reactivate() async {
    final provider = context.read<CustomerProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = await trySave(context, () => provider.setActive(widget.customerId, true),
        failure: 'The customer could not be reactivated. Please try again.');
    if (!saved) return;
    messenger.showSnackBar(SnackBar(content: Text('${_customer!.name} is active again')));
    if (mounted) await _loadData();
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) => Expanded(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.medium),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Column(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.medium),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Icon(icon, size: 22, color: AppColors.textPrimary),
                ),
                const SizedBox(height: AppSpace.xs),
                Text(label,
                    textAlign: TextAlign.center,
                    style: AppText.label.copyWith(color: AppColors.textPrimary)),
              ],
            ),
          ),
        ),
      );
}
