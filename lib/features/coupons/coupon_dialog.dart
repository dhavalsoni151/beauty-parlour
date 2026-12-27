import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/coupon.dart';

/// Lets the user type a code, or tap one that can be used on this bill. Returns
/// the coupon once it passes the rules, or null.
Future<Coupon?> showApplyCouponDialog(BuildContext context,
        {required DateTime date, required double subtotal}) =>
    showDialog<Coupon>(
      context: context,
      builder: (_) => _ApplyCouponDialog(date.toIso8601String(), subtotal),
    );

class _ApplyCouponDialog extends StatefulWidget {
  final String date;
  final double subtotal;
  const _ApplyCouponDialog(this.date, this.subtotal);

  @override
  State<_ApplyCouponDialog> createState() => _ApplyCouponDialogState();
}

class _ApplyCouponDialogState extends State<_ApplyCouponDialog> {
  final _code = TextEditingController();
  List<Coupon> _usable = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUsable();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  String? _problem(Coupon c) => c.problemFor(date: widget.date, subtotal: widget.subtotal);

  Future<void> _loadUsable() async {
    try {
      final all = await CouponDao().getAll();
      if (mounted) setState(() => _usable = [for (final c in all) if (_problem(c) == null) c]);
    } catch (e) {
      debugPrint('Listing coupons failed: $e'); // the code can still be typed
    }
  }

  Future<void> _apply() async {
    if (_code.text.trim().isEmpty) return setState(() => _error = tr('Enter a code'));
    String? error;
    Coupon? coupon;
    try {
      coupon = await CouponDao().findByCode(_code.text);
      error = coupon == null ? tr('There is no coupon with this code.') : _problem(coupon);
    } catch (e) {
      debugPrint('Checking a coupon failed: $e');
      error = tr('The coupon could not be checked. Please try again.');
    }
    if (!mounted) return;
    if (error == null) return Navigator.pop(context, coupon);
    setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(tr('Apply Coupon')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _code,
                textCapitalization: TextCapitalization.characters,
                decoration:
                    InputDecoration(labelText: tr('Coupon Code'), errorText: _error, errorMaxLines: 3),
                onSubmitted: (_) => _apply(),
              ),
              if (_usable.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(tr('Can be used on this bill:')),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final c in _usable)
                      ActionChip(
                        label: Text('${c.code} (${c.offer})'),
                        onPressed: () => Navigator.pop(context, c),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
          ElevatedButton(onPressed: _apply, child: Text(tr('Apply'))),
        ],
      );
}
