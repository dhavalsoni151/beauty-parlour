import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/booking.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/prepaid.dart';
import '../../core/models/reminder_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/bill_dialogs.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';
import '../photos/customer_photos.dart';
import '../bookings/bookings_screen.dart';
import '../prepaid/prepaid_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  final int customerId;

  /// Called when the customer may have changed, for a list beside this.
  final VoidCallback? onChanged;
  const CustomerProfileScreen({
    super.key,
    required this.customerId,
    this.onChanged,
  });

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
  List<String> _groups = const [];
  int _referred = 0;
  int _missed = 0;
  Prepaid? _credit;
  double _reward = 0;
  List<Prepaid> _advances = const [];
  List<Prepaid> _packages = const [];
  List<Booking> _bookings = const [];

  @override
  void initState() {
    super.initState();
    loadData(_fetch);
  }

  Future<void> _loadData() async {
    await loadData(_fetch);
    if (mounted) widget.onChanged?.call();
  }

  Future<void> _fetch() async {
    final customers = context.read<CustomerProvider>();
    final visits = context.read<VisitProvider>();
    _customer = await customers.getCustomer(widget.customerId);
    final referredBy = _customer?.referredBy;
    _referrer = referredBy == null
        ? null
        : await customers.getCustomer(referredBy);
    _referred = await customers.countReferred(widget.customerId);
    final groupIds =
        (await CustomerGroupDao().getMemberships())[widget.customerId] ??
        const {};
    _groups = [
      for (final g in await CustomerGroupDao().getAll())
        if (groupIds.contains(g.id)) g.name,
    ];
    _missed =
        (await AppointmentDao().getMissedCounts())[widget.customerId] ?? 0;
    _credit = await PrepaidDao().getCredit(widget.customerId);
    _reward = await RewardDao().getBalance(widget.customerId);
    _advances = await PrepaidDao().getOpenAdvances(widget.customerId);
    _packages = await PrepaidDao().getOpenPackages(
      customerId: widget.customerId,
    );
    _bookings = [
      for (final b in await BookingDao().getAll(customerId: widget.customerId))
        if (b.isOpen) b,
    ];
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
    if (!isReady || customer == null) {
      return Scaffold(
        appBar: AppBar(title: Text(tr('Customer'))),
        body: whenLoaded(
          () => EmptyState(
            title: tr('Customer Not Found'),
            subtitle: tr('They may have been removed.'),
            icon: Icons.person_off_rounded,
          ),
        ),
      );
    }

    final id = widget.customerId;
    final lastVisit = _stats?['last_visit'] as String?;
    final pending = (_stats?['total_pending'] as num? ?? 0).toDouble();
    final takesBookings =
        context.shows(AppFeature.appointments) &&
        context.shows(AppFeature.bridal);
    final sellsPrepaid = context.shows(AppFeature.prepaid);
    const gap = SizedBox(height: AppSpace.xl);
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Customer')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded),
            onPressed: () => _open('/customer/$id/edit'),
            tooltip: tr('Edit customer'),
          ),
          PopupMenuButton<void>(
            tooltip: tr('More for this customer'),
            itemBuilder: (_) => [
              PopupMenuItem(
                onTap: () => _open('/customer/$id/credit'),
                child: Text(tr('Credit')),
              ),
              PopupMenuItem(
                onTap: () => _open('/customer/$id/prices'),
                child: Text(tr('Prices')),
              ),
              if (takesBookings)
                PopupMenuItem(
                  onTap: () => _open('/bridal-booking/new?customerId=$id'),
                  child: Text(tr('New Bridal Booking')),
                ),
              if (sellsPrepaid) ...[
                PopupMenuItem(
                  onTap: () => _open('/customer/$id/sell-package'),
                  child: Text(tr('Sell Prepaid Package')),
                ),
                PopupMenuItem(
                  onTap: () => _open('/voucher/new?customerId=$id'),
                  child: Text(tr('Sell Gift Voucher')),
                ),
              ],
              if (customer.isActive)
                PopupMenuItem(
                  onTap: () => _setActive(false),
                  child: Text(tr('Deactivate Customer')),
                ),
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
                    Text(customer.name, style: context.text.title),
                    if ((customer.phone ?? '').isNotEmpty)
                      Text(customer.phone!, style: context.text.body),
                    Text(
                      lastVisit == null
                          ? tr('No visits yet')
                          : tr('Last visit {dateTime}', {
                              'dateTime': AppFormatters.formatDate(
                                DateTime.parse(lastVisit),
                              ),
                            }),
                      style: context.text.label,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          if (!customer.isActive) ...[
            Notice(
              tr('This customer is inactive and hidden from lists.'),
              action: TextButton(
                onPressed: () => _setActive(true),
                child: Text(tr('Reactivate')),
              ),
            ),
            const SizedBox(height: AppSpace.l),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _QuickAction(Icons.call_rounded, tr('Call'), _call),
              _QuickAction(Icons.chat_rounded, tr('WhatsApp'), _openWhatsApp),
              if (context.shows(AppFeature.appointments))
                _QuickAction(
                  Icons.event_rounded,
                  tr('Book'),
                  () => _open('/appointment/new?customerId=$id'),
                ),
              if (lastVisit != null)
                _QuickAction(
                  Icons.replay_rounded,
                  tr('Repeat'),
                  () => _open('/new-visit?customerId=$id&repeat=true'),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.l),
          _buildSummary(customer, pending),
          if (_details.isNotEmpty) ...[
            gap,
            SectionHeader(title: tr('Details')),
            const SizedBox(height: AppSpace.s),
            AppCard(
              children: [
                for (final (label, value) in _details) ValueRow(label, value),
              ],
            ),
          ],
          gap,
          SectionHeader(title: tr('Visits')),
          const SizedBox(height: AppSpace.s),
          _buildVisits(),
          // Loaded again with the rest, as a visit may have new ones.
          if (context.shows(AppFeature.photos))
            CustomerPhotos(
              key: ObjectKey(_visits),
              customerId: id,
              name: customer.name,
            ),
          if (_reminders.isNotEmpty) ...[
            gap,
            SectionHeader(title: tr('Reminder History')),
            const SizedBox(height: AppSpace.s),
            AppCard(
              divided: true,
              children: [
                for (final r in _reminders)
                  AppRow(
                    title: r.status.label,
                    subtitle: r.reason == null ? tr('Reminder') : tr(r.reason!),
                    trailing: Text(
                      AppFormatters.formatDate(DateTime.parse(r.reminderDate)),
                      style: context.text.label,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        button: ElevatedButton.icon(
          onPressed: () => _open('/new-visit?customerId=$id'),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(tr('New Visit')),
        ),
      ),
    );
  }

  Widget _buildSummary(Customer customer, double pending) => AppCard(
    divided: true,
    children: [
      if (pending > 0)
        Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: BesideOrBelow(
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tr('Still to pay'), style: context.text.body),
                Text(
                  AppFormatters.formatCurrency(pending),
                  style: context.text.title.copyWith(
                    color: context.colors.error,
                  ),
                ),
              ],
            ),
            OutlinedButton(onPressed: _receive, child: Text(tr('Receive'))),
          ),
        ),
      if (_credit case final credit? when credit.balance >= 1)
        AppRow(
          title: tr('Credit'),
          subtitle: tr('Paid earlier, for the next bill'),
          trailing: Text(
            AppFormatters.formatCurrency(credit.balance),
            style: context.text.row,
          ),
          onTap: () => _open('/customer/${widget.customerId}/credit'),
        ),
      if (_reward >= 1 &&
          context.watch<SettingsProvider>().loyaltyPercent != null)
        AppRow(
          title: tr('Loyalty reward'),
          subtitle: tr('To take off a later bill'),
          trailing: Text(
            AppFormatters.formatCurrency(_reward),
            style: context.text.row,
          ),
        ),
      for (final advance in _advances)
        AppRow(
          title: tr('Advance'),
          subtitle: tr('Paid for an appointment'),
          trailing: Text(
            AppFormatters.formatCurrency(advance.balance),
            style: context.text.row,
          ),
          onTap: () => _open('/appointment/${advance.appointmentId}'),
        ),
      for (final booking in _bookings)
        BookingRow(
          booking,
          onTap: () => _open('/bridal-booking/${booking.id}'),
        ),
      for (final package in _packages)
        PrepaidPackageRow(
          package,
          onTap: () => _open('/prepaid-package/${package.id}'),
        ),
      Padding(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Figures([
          (tr('Visits'), '${_stats?['total_visits'] ?? 0}'),
          (
            tr('Billed'),
            AppFormatters.formatCurrency(
              (_stats?['total_billed'] as num? ?? 0).toDouble(),
            ),
          ),
          (
            tr('Paid'),
            AppFormatters.formatCurrency(
              (_stats?['total_paid'] as num? ?? 0).toDouble(),
            ),
          ),
        ]),
      ),
      if (customer.allergies != null)
        Notice(
          tr('Allergies: {allergies}', {'allergies': customer.allergies}),
          tone: NoticeTone.problem,
          rounded: false,
        ),
      if (_missed > 0)
        Notice(
          _missed == 1
              ? tr('Missed 1 appointment')
              : tr('Missed {missed} appointments', {'missed': _missed}),
          tone: NoticeTone.warning,
          rounded: false,
        ),
    ],
  );

  Widget _buildVisits() {
    if (_visits.isEmpty) {
      return EmptyState(
        title: tr('No Visits Yet'),
        subtitle: tr('Tap New Visit to make their first bill.'),
        icon: Icons.spa_rounded,
      );
    }
    final shown = _showAllVisits
        ? _visits
        : _visits.take(_firstVisits).toList();
    return AppCard(
      divided: true,
      children: [
        for (final v in shown) _visitRow(v, () => _open('/visit/${v.id}')),
        if (shown.length < _visits.length)
          TextButton(
            onPressed: () => setState(() => _showAllVisits = true),
            child: Text(
              tr('Show All {visits} Visits', {'visits': _visits.length}),
            ),
          ),
      ],
    );
  }

  static const _firstVisits = 10;

  Widget _visitRow(Visit v, VoidCallback onTap, {bool showPending = false}) =>
      AppRow(
        title: AppFormatters.formatDate(DateTime.parse(v.visitDate)),
        subtitle: (_serviceNames[v.id] ?? const []).join(', '),
        trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              AppFormatters.formatCurrency(
                showPending ? v.pendingAmount : v.finalTotal,
              ),
              style: context.text.row,
            ),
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
            title: tr('Which bill is being paid?'),
            builder: (sheet) => AppCard(
              divided: true,
              children: [
                for (final v in unpaid)
                  _visitRow(
                    v,
                    () => Navigator.pop(sheet, v),
                    showPending: true,
                  ),
              ],
            ),
          );
    if (bill == null || !mounted) return;
    if (await showReceivePaymentDialog(context, bill) && mounted)
      await _loadData();
  }

  Future<void> _call() => _contact(
    (phone) async => await PhoneService().dial(phone)
        ? null
        : tr('This device cannot make calls.'),
  );

  Future<void> _openWhatsApp() => _contact((phone) async {
    final business = context.read<SettingsProvider>().usesWhatsAppBusiness;
    final number = PhoneService.whatsAppNumber(phone);
    if (number == null) {
      return tr(
        '{phone} is not a full phone number. Edit the customer to correct it.',
        {'phone': phone},
      );
    }
    return await PhoneService().openWhatsApp(number, business: business)
        ? null
        : tr('WhatsApp is not installed on this phone.');
  });

  /// Runs [open] with the customer's phone number, and shows the message it
  /// returns when it didn't work.
  Future<void> _contact(Future<String?> Function(String phone) open) async {
    final messenger = ScaffoldMessenger.of(context);
    final phone = _customer!.phone ?? '';
    String? problem;
    if (phone.isEmpty) {
      problem = tr(
        '{customer} has no phone number. Edit the customer to add one.',
        {'customer': _customer!.name},
      );
    } else {
      try {
        problem = await open(phone);
      } catch (e) {
        debugPrint('Contacting a customer failed: $e');
        problem = tr('That did not work. Please try again.');
      }
    }
    if (problem != null) messenger.say(problem);
  }

  List<(String, String)> get _details => [
    if (_groups.isNotEmpty) (tr('Groups'), _groups.join(', ')),
    if (_customer!.skinType != null)
      (tr('Skin type'), tr(_customer!.skinType!)),
    if (_customer!.hairFormula != null)
      (tr('Hair colour formula'), _customer!.hairFormula!),
    if (_customer!.preferences != null)
      (tr('Preferences'), _customer!.preferences!),
    if ((_customer!.notes ?? '').isNotEmpty) (tr('Notes'), _customer!.notes!),
    if (_customer!.birthDate != null)
      (tr('Birthday'), AppFormatters.formatBirthDate(_customer!.birthDate)),
    if (_referrer != null) (tr('Referred by'), _referrer!.name),
    if (_referred > 0)
      (
        tr('Referred'),
        _referred == 1
            ? tr('1 customer')
            : tr('{referred} customers', {'referred': _referred}),
      ),
  ];

  /// Nothing is lost by hiding a customer, so this is undone instead of asked.
  Future<void> _setActive(bool active) async {
    final provider = context.read<CustomerProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final name = _customer!.name;
    Future<void> change(bool active) async {
      await provider.setActive(widget.customerId, active);
      if (mounted) await _loadData();
    }

    final saved = await trySave(
      context,
      () => change(active),
      failure: tr('The customer could not be changed. Please try again.'),
    );
    if (!saved) return;
    active
        ? messenger.say(tr('{name} is active again', {'name': name}))
        : messenger.say(
            tr('{name} is hidden from lists. Their history is kept.', {
              'name': name,
            }),
            undo: () => change(true),
          );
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
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(AppRadius.medium),
                border: Border.all(color: context.colors.divider),
              ),
              child: Icon(icon, size: 22, color: context.colors.textPrimary),
            ),
            const SizedBox(height: AppSpace.xs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: context.text.label.copyWith(
                  color: context.colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
