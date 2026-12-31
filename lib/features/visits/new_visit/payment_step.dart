import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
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
      helpText: tr('Select Visit Date'),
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
      if (bill.typedPrices case final typed when typed.isNotEmpty) ...[
        const SizedBox(height: AppSpace.m),
        AppCard(
          padding: EdgeInsets.zero,
          children: [
            CheckboxListTile(
              title: Text(tr('Save for the next bills of {customer}', {'customer': customer.name})),
              subtitle: Text([
                for (final line in typed)
                  '${line.service.name} ${AppFormatters.formatCurrency(line.price)}',
              ].join(', ')),
              value: bill.keepPrices,
              onChanged: isSaved
                  ? null
                  : (keep) {
                      bill.keepPrices = keep!;
                      onChanged();
                    },
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpace.xl),
      if (bill.isEditing)
        Notice(
          tr('Payments stay as they are: {paid} '
          'received. Use Receive Payment on the bill to add one.', {'paid': AppFormatters.formatCurrency(bill.paid)}),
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
              label: Text(tr('Use a Gift Voucher')),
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
            label: Text(tr('Add Another Payment Method')),
          ),
        ),
      if (bill.extra > 0)
        AppCard(children: [
          AppRow(
            title: tr('Kept as credit'),
            subtitle: tr('For the next bills of {customer}', {'customer': customer.name}),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(AppFormatters.formatCurrency(bill.extra), style: context.text.row),
              if (!isSaved)
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: tr('Remove the Extra'),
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
            label: Text(tr('Keep Extra as Credit')),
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
      title: tr('Keep Extra as Credit'),
      message: tr('How much more than {receivedNow} did '
          '{customer} pay? It can be used for later bills.', {'receivedNow': AppFormatters.formatCurrency(bill.receivedNow), 'customer': customer.name}),
      confirm: tr('Keep'),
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
      title: Text(tr('{serviceName} session', {'serviceName': p.source.serviceName})),
      subtitle: Text(p.amount > 0
          ? tr('{amount} from the package. '
              '{sessionsLeft} left after this', {'amount': AppFormatters.formatCurrency(p.amount), 'sessionsLeft': p.source.sessionsLeft - 1})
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
      Text(tr('Paid earlier'), style: context.text.heading),
      const SizedBox(height: AppSpace.s),
      AppCard(
        divided: true,
        children: [
          for (final p in _offered)
            if (p.isPackage) _packageTile(p) else SwitchListTile(
              title: Text(p.isVoucher ? tr('Voucher {codeLabel}',
                  {'codeLabel': p.source.codeLabel}) : p.source.kind.label),
              subtitle: Text(bill.problemWith(p) ?? (p.amount > 0
                  ? tr('Using {amount} of '
                      '{balance}', {'amount': AppFormatters.formatCurrency(p.amount), 'balance': AppFormatters.formatCurrency(p.source.balance)})
                  : tr('{balance} to use',
                      {'balance': AppFormatters.formatCurrency(p.source.balance)})) +
                  // Nothing is left behind on a completed appointment.
                  (p.source.kind == PrepaidKind.advance && p.amount < p.source.balance
                      ? '. ${tr('The rest becomes credit')}'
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
              Text(tr('To pay'), style: context.text.body),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(AppFormatters.formatCurrency(bill.total), style: context.text.amount),
              ),
              Text('${customer.name}, ${bill.servicesLabel}', style: context.text.label),
              if (bill.rewardEarned > 0)
                Text(
                  tr('Earns a reward of {rewardEarned} once paid',
                      {'rewardEarned': AppFormatters.formatCurrency(bill.rewardEarned)}),
                  style: context.text.label,
                ),
            ],
          ),
        ),
        if (bill.coupon case final coupon?)
          AppRow(
            title: tr('Coupon {code} ({offer})', {'code': coupon.code, 'offer': coupon.offer}),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('- ${AppFormatters.formatCurrency(bill.discountAmount)}', style: context.text.row),
                if (!isSaved)
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    tooltip: tr('Remove Coupon'),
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
            title: tr('Discount'),
            trailing: Text(
              bill.discountAmount > 0
                  ? '- ${AppFormatters.formatCurrency(bill.discountAmount)}'
                  : tr('Add'),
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
            title: Text(tr('Loyalty Reward')),
            subtitle: Text(bill.rewardUsed > 0
                ? tr('- {rewardUsed} of '
                    '{rewardBalance}', {'rewardUsed': AppFormatters.formatCurrency(bill.rewardUsed), 'rewardBalance': AppFormatters.formatCurrency(bill.rewardBalance)})
                : tr('{rewardBalance} to use',
                    {'rewardBalance': AppFormatters.formatCurrency(bill.rewardBalance)})),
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
          title: tr('Visit date'),
          trailing: Text(isToday ? tr('Today, {date}',
              {'date': date}) : date, style: context.text.row),
          onTap: isSaved ? null : () => _pickDate(context),
        ),
      ],
    );
  }

  Widget _status() {
    final left = AppFormatters.formatCurrency(bill.pending);
    return switch (bill.status) {
      PaymentStatus.paid => Notice(tr('Paid in full'), tone: NoticeTone.success),
      PaymentStatus.partiallyPaid => Notice(
        tr('Partly paid, {left} still to pay', {'left': left}),
        tone: NoticeTone.warning,
      ),
      _ => Notice(tr('Not paid yet, {left} still to pay',
          {'left': left}), tone: NoticeTone.warning),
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
    label: bill.isEditing ? tr('Total') : tr('Received now'),
    value: AppFormatters.formatCurrency(bill.isEditing ? bill.total : bill.receivedNow),
    button: ElevatedButton(
      onPressed: isSaving || isSaved ? null : onSave,
      child: isSaving
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(
              isSaved
                  ? tr('Saved')
                  : bill.isEditing
                  ? tr('Update Bill')
                  : tr('Save Bill'),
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
                child: Text(isFirst ? tr('How is it paid?') : tr('And the rest?'), style: context.text.heading),
              ),
              if (!isFirst)
                IconButton(
                  onPressed: () {
                    bill.payments.remove(payment);
                    onChanged();
                  },
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: tr('Remove This Payment'),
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
            label: isOnly ? tr('Amount Received') : tr('{method} Amount',
                {'method': payment.method.label}),
            amount: payment.amount,
            max: limit,
            limitMessage: isOnly
                ? tr('The bill is {limit}, so that is the most to enter.', {'limit': money(limit)})
                : tr('Only {limit} is left to pay.', {'limit': money(limit)}),
            style: context.text.title,
            onChanged: _setAmount,
          ),
          if (limit > 0)
            Wrap(
              spacing: AppSpace.s,
              children: [
                ActionChip(
                  label: Text(isOnly
                    ? tr('Full {amount}', {'amount': money(limit)})
                    : tr('Rest {amount}', {'amount': money(limit)})),
                  onPressed: () => _setAmount(limit),
                ),
                if (isOnly) ...[
                  ActionChip(label: Text(tr('Half {half}',
                      {'half': money(half)})), onPressed: () => _setAmount(half)),
                  ActionChip(label: Text(tr('Pay later')), onPressed: () => _setAmount(0)),
                ],
              ],
            ),
          // The amount to pay is the rest of the bill until one is entered.
          if (payment.method == PaymentMethod.upi) ...[
            const SizedBox(height: AppSpace.m),
            UpiPaymentCode(
              amount: payment.amount > 0 ? payment.amount : limit,
              note: tr('Bill of {visitDate}', {'visitDate': AppFormatters.formatDate(visitDate)}),
            ),
          ],
        ],
      ),
    );
  }
}
