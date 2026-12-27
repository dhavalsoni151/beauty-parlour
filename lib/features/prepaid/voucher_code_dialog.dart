import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/prepaid.dart';

/// Asks for a voucher's code. Returns the voucher if it can be used on [date],
/// or null.
Future<Prepaid?> showVoucherCodeDialog(BuildContext context, {required DateTime date}) =>
    showDialog<Prepaid>(
      context: context,
      builder: (_) => _VoucherCodeDialog(date.toIso8601String()),
    );

class _VoucherCodeDialog extends StatefulWidget {
  final String date;
  const _VoucherCodeDialog(this.date);

  @override
  State<_VoucherCodeDialog> createState() => _VoucherCodeDialogState();
}

class _VoucherCodeDialogState extends State<_VoucherCodeDialog> {
  final _code = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _use() async {
    if (_code.text.trim().isEmpty) return setState(() => _error = tr('Enter the code'));
    String? error;
    Prepaid? voucher;
    try {
      voucher = await PrepaidDao().findVoucher(_code.text);
      error = voucher == null ? tr('There is no voucher with this code.') : voucher.problemOn(widget.date);
    } catch (e) {
      debugPrint('Checking a voucher failed: $e');
      error = tr('The voucher could not be checked. Please try again.');
    }
    if (!mounted) return;
    if (error == null) return Navigator.pop(context, voucher);
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Gift Voucher')),
        scrollable: true,
        content: TextField(
          controller: _code,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9 -]')),
            LengthLimitingTextInputFormatter(12),
          ],
          decoration: InputDecoration(
              labelText: tr('Code'), hintText: 'XXXX-XXXX', errorText: _error, errorMaxLines: 3),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _use(),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Back'))),
          ElevatedButton(onPressed: _use, child: Text(tr('Use'))),
        ],
      );
}
