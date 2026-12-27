import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/cash_closing.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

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
    loadData(_load, keepOld: false);
  }

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 10),
      lastDate: today,
      helpText: tr('Select Day to Close'),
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
        failure: tr('The closing could not be saved. Please try again.'));
    if (!mounted) return;
    setState(() => _isSaving = false);
    if (!saved) return;
    feelSaved();
    showMessage(context, tr('{date} closed', {'date': AppFormatters.formatDate(_date)}));
    await loadData(_load);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.colors.background,
        appBar: AppBar(title: Text(tr('Cash Closing'))),
        bottomNavigationBar: !isReady
            ? null
            : BottomActionBar(
                label: tr('Cash expected'),
                value: AppFormatters.formatCurrency(_typed.expectedCash),
                button: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  child: Text(_day.closing == null ? tr('Close Day') : tr('Update Closing')),
                ),
              ),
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
          AppCard(children: [
          TextFormField(
            controller: _openingCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(
              labelText: tr('Cash at the Start of the Day *'),
              prefixText: '₹ ',
              helperText: _day.closing == null && _day.previous != null
                  ? tr('Counted on {dateTime}. '
                      'Change it if cash was added or taken out.', {'dateTime': AppFormatters.formatDate(DateTime.parse(_day.previous!.date))})
                  : null,
              helperMaxLines: 2,
            ),
            validator: (v) => v == null || v.isEmpty ? tr('Enter an amount, or 0') : null,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          ValueRow(tr('Cash payments received'), '+ ${AppFormatters.formatCurrency(_day.cashReceived)}'),
          ValueRow(tr('Cash expenses'), '- ${AppFormatters.formatCurrency(_day.cashSpent)}'),
          const SizedBox(height: 12),
          TextFormField(
            controller: _countedCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: digits,
            decoration: InputDecoration(labelText: tr('Cash Counted *'), prefixText: '₹ '),
            validator: (v) => v == null || v.isEmpty ? tr('Enter the cash you counted') : null,
            onChanged: (_) => setState(() {}),
          ),
          if (counted) ...[
            const SizedBox(height: 12),
            _Difference(typed.difference),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _noteCtrl,
            maxLines: 2,
            decoration: InputDecoration(
                labelText: counted && typed.difference != 0 ? tr('Reason for the Difference *') : tr('Note (Optional)')),
            validator: (v) => _typed.difference != 0 && (v == null || v.trim().isEmpty)
                ? tr('Please say why the cash differs')
                : null,
          ),
          ]),
          const SizedBox(height: 24),
          Text(tr('Past Closings'),
              style: context.text.heading),
          const SizedBox(height: 12),
          if (_history.isEmpty)
            Text(tr('No day has been closed yet.'),
                style: context.text.body),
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
      amount == 0 ? tr('Matches') : (amount < 0 ? tr('{size} short', {'size': size}) : tr('{size} extra',
          {'size': size})),
      style: context.text.row.copyWith(color: amount == 0 ? context.colors.success : context.colors.error),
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
        : tr('{name}: {before} when closed, {now} now.', {
            'name': name,
            'before': AppFormatters.formatCurrency(before),
            'now': AppFormatters.formatCurrency(now),
          });
    return Notice(
      [
        tr('Cash records for this day changed after it was closed.'),
        change(tr('Payments'), closed.cashReceived, day.cashReceived),
        change(tr('Expenses'), closed.cashSpent, day.cashSpent),
        tr('Check the figures, then update the closing.'),
      ].where((line) => line.isNotEmpty).join('\n'),
      tone: NoticeTone.problem,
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
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s),
      child: AppCard(
        onTap: onTap,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(AppFormatters.formatDate(DateTime.parse(day.date)), style: context.text.row),
              ),
              _Difference(closing.difference),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text(
            tr('Expected {expectedCash} • '
            'Counted {countedCash}', {'expectedCash': AppFormatters.formatCurrency(closing.expectedCash), 'countedCash': AppFormatters.formatCurrency(closing.countedCash)}),
            style: context.text.label,
          ),
          if (closing.note.isNotEmpty) Text(closing.note, style: context.text.label),
          if (day.changedSinceClosing)
            StatusLabel(
                tr('Records changed after closing'), Icons.warning_amber_rounded, context.colors.error),
        ],
      ),
    );
  }
}
