import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/models/cash_closing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

/// Checks the cash in the drawer against a day's records, and lists earlier days.
class CashClosingScreen extends StatefulWidget {
  const CashClosingScreen({super.key});

  @override
  State<CashClosingScreen> createState() => _CashClosingScreenState();
}

class _CashClosingScreenState extends State<CashClosingScreen> with LoadsData {
  final _dao = CashClosingDao();
  final _formKey = GlobalKey<FormState>();
  final _openingCtrl = TextEditingController();
  final _countedCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  late CashDay _day;
  List<CashDay> _history = [];
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  @override
  void dispose() {
    _openingCtrl.dispose();
    _countedCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final day = await _dao.getDay(_date.toIso8601String().substring(0, 10));
    final history = await _dao.getHistory();
    if (!mounted) return;
    _day = day;
    _history = history;
    final closing = day.closing;
    final opening = closing?.openingCash ?? day.previous?.countedCash;
    _openingCtrl.text = opening?.toStringAsFixed(0) ?? '';
    _countedCtrl.text = closing?.countedCash.toStringAsFixed(0) ?? '';
    _noteCtrl.text = closing?.note ?? '';
  }

  void _open(DateTime date) {
    _date = date;
    loadData(_load);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
      helpText: 'Select Day to Close',
    );
    if (picked != null && mounted) _open(picked);
  }

  /// The closing as typed so far. Nothing counted yet reads as 0.
  CashClosing get _typed => CashClosing(
        date: _day.date,
        openingCash: double.tryParse(_openingCtrl.text) ?? 0,
        cashReceived: _day.cashReceived,
        cashSpent: _day.cashSpent,
        countedCash: double.tryParse(_countedCtrl.text) ?? 0,
        note: _noteCtrl.text.trim(),
      );

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _isSaving = true);
    final closing = _typed;
    final saved = await trySave(context, () => _dao.save(closing),
        failure: 'The closing could not be saved. Please try again.');
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('${AppFormatters.formatDate(_date)} closed')));
    await loadData(_load);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Cash Closing')),
        body: whenLoaded(
          () => ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
            itemCount: _history.length + 1,
            itemBuilder: (_, i) => i == 0
                ? _buildForm()
                : _PastClosing(
                    day: _history[i - 1],
                    onTap: () => _open(DateTime.parse(_history[i - 1].date)),
                  ),
          ),
        ),
      );

  Widget _buildForm() {
    final typed = _typed;
    final counted = _countedCtrl.text.isNotEmpty;
    final digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)];
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _isSaving ? null : _pickDate,
            icon: const Icon(Icons.event_rounded, size: 18),
            label: Text(AppFormatters.formatDate(_date)),
          ),
          const SizedBox(height: 16),
          if (_day.changedSinceClosing) ...[
            _ChangedWarning(_day),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _openingCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(
              labelText: 'Cash at the Start of the Day *',
              prefixText: '₹ ',
              helperText: _day.closing == null && _day.previous != null
                  ? 'Counted on ${AppFormatters.formatDate(DateTime.parse(_day.previous!.date))}. '
                      'Change it if cash was added or taken out.'
                  : null,
              helperMaxLines: 2,
            ),
            validator: (v) => v == null || v.isEmpty ? 'Enter an amount, or 0' : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          _AmountRow('Cash payments received', '+ ', _day.cashReceived),
          _AmountRow('Cash expenses', '- ', _day.cashSpent),
          const Divider(height: 20),
          _AmountRow('Cash expected', '', typed.expectedCash, bold: true),
          const SizedBox(height: 12),
          TextFormField(
            controller: _countedCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: const InputDecoration(labelText: 'Cash Counted *', prefixText: '₹ '),
            validator: (v) => v == null || v.isEmpty ? 'Enter the cash you counted' : null,
            onChanged: (_) => setState(() {}),
          ),
          if (counted) ...[
            const SizedBox(height: 10),
            _Difference(typed.difference),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: InputDecoration(
                labelText: counted && typed.difference != 0 ? 'Reason for the Difference *' : 'Note (Optional)'),
            validator: (v) => _typed.difference != 0 && (v == null || v.trim().isEmpty)
                ? 'Please say why the cash differs'
                : null,
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _isSaving ? null : _save,
              child: Text(_day.closing == null ? 'Close Day' : 'Update Closing'),
            ),
          ),
          const SizedBox(height: 28),
          const Text('Past Closings',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 10),
          if (_history.isEmpty)
            const Text('No day has been closed yet.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _AmountRow extends StatelessWidget {
  final String label;
  final String sign;
  final double amount;
  final bool bold;
  const _AmountRow(this.label, this.sign, this.amount, {this.bold = false});

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: bold ? 16 : 14,
      fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
      color: AppColors.textPrimary,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text('$sign${AppFormatters.formatCurrency(amount)}', style: style),
        ],
      ),
    );
  }
}

/// Says in words and colour whether the cash matched.
class _Difference extends StatelessWidget {
  final double amount;
  const _Difference(this.amount);

  @override
  Widget build(BuildContext context) {
    final size = AppFormatters.formatCurrency(amount.abs());
    return Text(
      amount == 0 ? 'Matches' : (amount < 0 ? '$size short' : '$size extra'),
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: amount == 0 ? AppColors.success : AppColors.error,
      ),
    );
  }
}

class _ChangedWarning extends StatelessWidget {
  final CashDay day;
  const _ChangedWarning(this.day);

  @override
  Widget build(BuildContext context) {
    final closed = day.closing!;
    String change(String name, double before, double now) => before == now
        ? ''
        : '\n$name: ${AppFormatters.formatCurrency(before)} when closed, '
            '${AppFormatters.formatCurrency(now)} now.';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration:
          BoxDecoration(color: AppColors.errorLight, borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Cash records for this day changed after it was closed.'
              '${change('Payments', closed.cashReceived, day.cashReceived)}'
              '${change('Expenses', closed.cashSpent, day.cashSpent)}'
              '\nCheck the figures, then update the closing.',
              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class _PastClosing extends StatelessWidget {
  final CashDay day;
  final VoidCallback onTap;
  const _PastClosing({required this.day, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final closing = day.closing!;
    final needsAttention = closing.difference != 0 || day.changedSinceClosing;
    const small = TextStyle(fontSize: 12, color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: needsAttention ? AppColors.error : AppColors.divider),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(AppFormatters.formatDate(DateTime.parse(day.date)),
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    ),
                    _Difference(closing.difference),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                    'Expected ${AppFormatters.formatCurrency(closing.expectedCash)} • '
                    'Counted ${AppFormatters.formatCurrency(closing.countedCash)}',
                    style: small),
                if (closing.note.isNotEmpty) Text(closing.note, style: small),
                if (day.changedSinceClosing)
                  const Text('Records changed after closing',
                      style: TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.error)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
