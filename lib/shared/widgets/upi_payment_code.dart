import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' show Barcode, BarcodeBar;
import 'package:provider/provider.dart';

import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/upi.dart';

/// Lets the customer pay [amount] by scanning a code: one made for this amount
/// when the parlour's UPI ID is set, otherwise the uploaded image. Without
/// either, nothing is shown.
class UpiPaymentCode extends StatelessWidget {
  final double amount;

  /// Shown to both sides in their UPI app, so it must not say who the
  /// customer is.
  final String note;
  const UpiPaymentCode({super.key, required this.amount, required this.note});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final path = settings.scannerImagePath;
    final Widget code;
    if (settings.upiId.isNotEmpty) {
      if (amount <= 0) return const SizedBox.shrink();
      code = Column(
        children: [
          QrCode(
            data: upiLink(
              id: settings.upiId,
              payee: settings.brand.name,
              amount: amount,
              note: note,
            ),
            label: 'Code to pay ${AppFormatters.formatCurrencyExact(amount)}',
          ),
          Text(
            AppFormatters.formatCurrencyExact(amount),
            style: const TextStyle(
                fontSize: 18, fontWeight: FontWeight.w800, color: Colors.black),
          ),
          Text(settings.upiId,
              style: const TextStyle(fontSize: 12, color: Colors.black54),
              textAlign: TextAlign.center),
        ],
      );
    } else if (path != null && File(path).existsSync()) {
      code = ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(File(path), height: 200, fit: BoxFit.contain),
      );
    } else {
      return const SizedBox.shrink();
    }
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          const Text('Scan to Pay',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          code,
          const SizedBox(height: 8),
          const Text(
            'The app can\'t see whether the money arrived. '
            'Check your UPI app before you save.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// A black QR code on white, whatever the theme, so that phones can read it.
class QrCode extends StatelessWidget {
  final String data;

  /// Read out by screen readers.
  final String label;
  final double size;
  const QrCode({super.key, required this.data, required this.label, this.size = 200});

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        image: true,
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(16), // readers need an empty edge
          child: CustomPaint(size: Size.square(size), painter: _QrPainter(data)),
        ),
      );
}

class _QrPainter extends CustomPainter {
  final String data;
  _QrPainter(this.data);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false; // no thin gaps between the squares
    for (final part in Barcode.qrCode().make(data, width: size.width, height: size.height)) {
      if (part is BarcodeBar && part.black) {
        canvas.drawRect(Rect.fromLTWH(part.left, part.top, part.width, part.height), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
