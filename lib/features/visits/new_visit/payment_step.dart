import 'package:flutter/material.dart';

import '../../../core/models/app_feature.dart';
import '../../../core/models/customer_models.dart';
import '../../../core/models/prepaid.dart';
import '../../../core/models/staff.dart';
import '../../../core/models/visit_models.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/amount_field.dart';
import '../../../shared/widgets/bill_dialogs.dart';
import '../../../shared/widgets/design.dart';
import '../../../shared/widgets/upi_payment_code.dart';
import '../../prepaid/voucher_code_dialog.dart';
import '../../staff/staff_choice.dart';
import '../bill_draft.dart';
import 'discount_sheet.dart';
import 'services_step.dart';

/// Step 3 of a new visit: the discount, the date and how it is paid.
class PaymentStep extends StatelessWidget {
  final BillDraft bill;
  final Customer customer;
  final DateTime visitDate;
  final bool isSaved;
  final List<Staff> staff;

  /// Called after [bill] was changed.
  final VoidCallback onChanged;
  final ValueChanged<DateTime> onDateChanged;

  const PaymentStep({
    super.key,
    required this.bill,
    required this.customer,
    required this.visitDate,
    required this.isSaved,
    this.staff = const [],
    required this.onChanged,
    required this.onDateChanged,
  });

  Future<void> _pickDate(BuildContext context) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: visitDate.isAfter(today) ? today : visitDate,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
      helpText: 'Select Visit Date',
    );
    if (picked != null) onDateChanged(picked);
  }

  /// Nothing is left to receive, because it was all paid earlier.
  bool get isAllPrepaid => bill.prepaidUsed > 0 && bill.prepaidUsed >= bill.total;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(AppSpace.l),
    children: [
      _billCard(context),
      const SizedBox(height: AppSpace.xl),
      if (bill.isEditing)
        Notice(
          'Payments stay as they are: ${AppFormatters.formatCurrency(bill.paid)} '
          'received. Use Receive Payment on the bill to add one.',
        )
      else ...[
        if (_offered.isNotEmpty) ...[
          _prepaid(context),
          const SizedBox(height: AppSpace.xl),
        ],
        if (!isSaved && bill.pending > 0 && context.shows(AppFeature.prepaid)) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _useVoucher(context),
              icon: const Icon(Icons.redeem_rounded, size: 20),
              label: const Text('Use a Gift Voucher'),
            ),
          ),
          const SizedBox(height: AppSpace.s),
        ],
        if (!isAllPrepaid)
          for (final payment in bill.payments)
          _PaymentEntry(
            key: ObjectKey(payment),
            bill: bill,
            payment: payment,
            visitDate: visitDate,
            onChanged: onChanged,
          ),
      ],
      const SizedBox(height: AppSpace.m),
      if (bill.total > 0) _status(),
      if (bill.canSplit)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () {
              bill.split();
              onChanged();
            },
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Add Another Payment Method'),
          ),
        ),
      if (bill.extra > 0)
        AppCard(children: [
          AppRow(
            title: 'Kept as credit',
            subtitle: 'For the next bills of ${customer.name}',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(AppFormatters.formatCurrency(bill.extra), style: context.text.row),
              if (!isSaved)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Remove the Extra',
                  onPressed: () {
                    bill.extra = 0;
                    onChanged();
                  },
                ),
            ]),
          ),
        ])
      else if (bill.canKeepExtra && !isSaved)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => _keepExtra(context),
            icon: const Icon(Icons.savings_rounded, size: 20),
            label: const Text('Keep Extra as Credit'),
          ),
        ),
    ],
  );

  Future<void> _useVoucher(BuildContext context) async {
    final voucher = await showVoucherCodeDialog(context, date: visitDate);
    if (voucher == null) return;
    bill.addVoucher(voucher);
    onChanged();
  }

  /// Asks how much more than the bill was paid.
  Future<void> _keepExtra(BuildContext context) async {
    final money = await askMoney(
      context,
      title: 'Keep Extra as Credit',
      message: 'How much more than ${AppFormatters.formatCurrency(bill.receivedNow)} did '
          '${customer.name} pay? It can be used for later bills.',
      confirm: 'Keep',
    );
    if (money == null) return;
    bill.extra = money.amount;
    onChanged();
  }

  /// Money received earlier, and the packages for a service on this bill.
  List<BillPrepaid> get _offered => [
    for (final p in bill.prepaid)
      if (!p.isPackage ||
          p.amount > 0 ||
          bill.lines.any((l) =>
              l.service.id == p.source.serviceId &&
              !l.isPackageItem &&
              !l.isSession &&
              l.quantity == 1))
        p,
  ];

  Widget _packageTile(BillPrepaid p) {
    final problem = bill.problemWith(p);
    return SwitchListTile(
      title: Text('${p.source.serviceName} session'),
      subtitle: Text(p.amount > 0
          ? '${AppFormatters.formatCurrency(p.amount)} from the package. '
              '${p.source.sessionsLeft - 1} left after this'
          : problem ?? p.source.sessionsLabel),
      value: p.amount > 0,
      onChanged: isSaved || problem != null
          ? null
          : (use) {
              bill.usePrepaid(p, use);
              onChanged();
            },
    );
  }

  Widget _prepaid(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Paid earlier', style: context.text.heading),
      const SizedBox(height: AppSpace.s),
      AppCard(
        divided: true,
        children: [
          for (final p in _offered)
            if (p.isPackage) _packageTile(p) else SwitchListTile(
              title: Text(p.isVoucher ? 'Voucher ${p.source.codeLabel}' : p.source.kind.label),
              subtitle: Text(bill.problemWith(p) ?? (p.amount > 0
                  ? 'Using ${AppFormatters.formatCurrency(p.amount)} of '
                      '${AppFormatters.formatCurrency(p.source.balance)}'
                  : '${AppFormatters.formatCurrency(p.source.balance)} to use') +
                  // Nothing is left behind on a completed appointment.
                  (p.source.kind == PrepaidKind.advance && p.amount < p.source.balance
                      ? '. The rest becomes credit'
                      : '')),
              value: p.isUsed,
              onChanged: isSaved
                  ? null
                  : (use) {
                      bill.usePrepaid(p, use);
                      onChanged();
                    },
            ),
        ],
      ),
    ],
  );

  Widget _billCard(BuildContext context) {
    final isToday = DateUtils.isSameDay(visitDate, DateTime.now());
    final date = AppFormatters.formatDate(visitDate);
    return AppCard(
      divided: true,
      children: [
        Padding(
          padding: const EdgeInsets.all(AppSpace.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('To pay', style: context.text.body),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(AppFormatters.formatCurrency(bill.total), style: context.text.amount),
              ),
              Text('${customer.name}, ${bill.servicesLabel}', style: context.text.label),
              if (bill.rewardEarned > 0)
                Text(
                  'Earns a reward of ${AppFormatters.formatCurrency(bill.rewardEarned)} once paid',
                  style: context.text.label,
                ),
            ],
          ),
        ),
        if (bill.coupon case final coupon?)
          AppRow(
            title: 'Coupon ${coupon.code} (${coupon.offer})',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('- ${AppFormatters.formatCurrency(bill.discountAmount)}', style: context.text.row),
                if (!isSaved)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: 'Remove Coupon',
                    onPressed: () {
                      bill.removeCoupon();
                      onChanged();
                    },
                  ),
              ],
            ),
          )
        else if (bill.discountable > 0)
          AppRow(
            title: 'Discount',
            trailing: Text(
              bill.discountAmount > 0
                  ? '- ${AppFormatters.formatCurrency(bill.discountAmount)}'
                  : 'Add',
              style: context.text.row,
            ),
            onTap: isSaved
                ? null
                : () => showDiscountSheet(
                    context,
                    bill: bill,
                    visitDate: visitDate,
                    onChanged: onChanged,
                  ),
          ),
        if (bill.rewardBalance > 0)
          SwitchListTile(
            title: const Text('Loyalty Reward'),
            subtitle: Text(bill.rewardUsed > 0
                ? '- ${AppFormatters.formatCurrency(bill.rewardUsed)} of '
                    '${AppFormatters.formatCurrency(bill.rewardBalance)}'
                : '${AppFormatters.formatCurrency(bill.rewardBalance)} to use'),
            value: bill.useReward,
            onChanged: isSaved
                ? null
                : (use) {
                    bill.useReward = use;
                    onChanged();
                  },
          ),
        if (bill.lines.isNotEmpty)
          ...staffRow(
            context,
            staff: staff,
            isEnabled: !isSaved,
            services: [for (final l in bill.lines) (name: l.service.name, staffId: l.staffId)],
            onChanged: (i, id) {
              bill.lines[i].staffId = id;
              onChanged();
            },
          ),
        AppRow(
          title: 'Visit date',
          trailing: Text(isToday ? 'Today, $date' : date, style: context.text.row),
          onTap: isSaved ? null : () => _pickDate(context),
        ),
      ],
    );
  }

  Widget _status() {
    final left = AppFormatters.formatCurrency(bill.pending);
    return switch (bill.status) {
      PaymentStatus.paid => const Notice('Paid in full', tone: NoticeTone.success),
      PaymentStatus.partiallyPaid => Notice(
        'Partly paid, $left still to pay',
        tone: NoticeTone.warning,
      ),
      _ => Notice('Not paid yet, $left still to pay', tone: NoticeTone.warning),
    };
  }
}

/// What is received and the button to save. Like [ServicesBar], it belongs in
/// [Scaffold.bottomNavigationBar].
class PaymentBar extends StatelessWidget {
  final BillDraft bill;
  final bool isSaving;
  final bool isSaved;
  final VoidCallback onSave;
  const PaymentBar({
    super.key,
    required this.bill,
    required this.isSaving,
    required this.isSaved,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) => BottomActionBar(
    label: bill.isEditing ? 'Total' : 'Received now',
    value: AppFormatters.formatCurrency(bill.isEditing ? bill.total : bill.receivedNow),
    button: ElevatedButton(
      onPressed: isSaving || isSaved ? null : onSave,
      child: isSaving
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(
              isSaved
                  ? 'Saved'
                  : bill.isEditing
                  ? 'Update Bill'
                  : 'Save Bill',
            ),
    ),
  );
}

/// The method and amount of one payment.
class _PaymentEntry extends StatelessWidget {
  final BillDraft bill;
  final BillPayment payment;
  final DateTime visitDate;
  final VoidCallback onChanged;
  const _PaymentEntry({
    super.key,
    required this.visitDate,
    required this.bill,
    required this.payment,
    required this.onChanged,
  });

  void _setAmount(double amount) {
    bill.setPaid(payment, amount);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final isFirst = payment == bill.payments.first;
    final isOnly = bill.payments.length == 1;
    final limit = bill.limitFor(payment);
    final half = (limit / 2).roundToDouble();
    String money(double amount) => AppFormatters.formatCurrency(amount);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(isFirst ? 'How is it paid?' : 'And the rest?', style: context.text.heading),
              ),
              if (!isFirst)
                IconButton(
                  onPressed: () {
                    bill.payments.remove(payment);
                    onChanged();
                  },
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Remove This Payment',
                ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Wrap(
            spacing: AppSpace.s,
            children: [
              for (final method in bill.methodsFor(payment))
                ChoiceChip(
                  label: Text(method.label),
                  selected: method == payment.method,
                  onSelected: (_) {
                    payment.method = method;
                    onChanged();
                  },
                ),
            ],
          ),
          const SizedBox(height: AppSpace.m),
          AmountField(
            label: isOnly ? 'Amount Received' : '${payment.method.label} Amount',
            amount: payment.amount,
            max: limit,
            limitMessage: isOnly
                ? 'The bill is ${money(limit)}, so that is the most to enter.'
                : 'Only ${money(limit)} is left to pay.',
            style: context.text.title,
            onChanged: _setAmount,
          ),
          if (limit > 0)
            Wrap(
              spacing: AppSpace.s,
              children: [
                ActionChip(
                  label: Text('${isOnly ? 'Full' : 'Rest'} ${money(limit)}'),
                  onPressed: () => _setAmount(limit),
                ),
                if (isOnly) ...[
                  ActionChip(label: Text('Half ${money(half)}'), onPressed: () => _setAmount(half)),
                  ActionChip(label: const Text('Pay later'), onPressed: () => _setAmount(0)),
                ],
              ],
            ),
          // The amount to pay is the rest of the bill until one is entered.
          if (payment.method == PaymentMethod.upi) ...[
            const SizedBox(height: AppSpace.m),
            UpiPaymentCode(
              amount: payment.amount > 0 ? payment.amount : limit,
              note: 'Bill of ${AppFormatters.formatDate(visitDate)}',
            ),
          ],
        ],
      ),
    );
  }
}
