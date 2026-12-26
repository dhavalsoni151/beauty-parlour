import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/models/brand.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';

String _discountLabel(Visit visit) =>
    visit.couponCode == null ? 'Discount' : 'Discount (${visit.couponCode})';

/// The amounts under a bill's services, as label and value. They always add up:
/// the total less what was paid and written off is the balance.
List<(String, String)> receiptAmounts(Visit visit) {
  final writtenOff = visit.finalTotal - visit.totalPaid - visit.pendingAmount;
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  return [
    if (visit.discountAmount > 0) ...[
      ('Subtotal', money(visit.subtotal)),
      (_discountLabel(visit), '- ${money(visit.discountAmount)}'),
    ],
    ('Total', money(visit.finalTotal)),
    ('Paid', money(visit.totalPaid)),
    if (writtenOff >= 0.01) ('Written off', money(writtenOff)),
    ('Balance due', money(visit.pendingAmount)),
  ];
}

/// The message sent with a bill. It can be sent long after the visit, so it
/// gives the date.
String billMessage(Visit visit, String parlourName) {
  final customer = (visit.customerName ?? '').trim();
  final thanks = 'thank you for visiting $parlourName!';
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  return [
    customer.isEmpty ? 'T${thanks.substring(1)}' : 'Hi $customer, $thanks',
    'Your visit on ${AppFormatters.formatDate(DateTime.parse(visit.visitDate))}:',
    for (final s in visit.services)
      '• ${s.serviceNameSnapshot}${s.quantity > 1 ? ' ×${s.quantity}' : ''} — ${money(s.total)}',
    if (visit.discountAmount > 0) '${_discountLabel(visit)}: ${money(visit.discountAmount)}',
    'Total: ${money(visit.finalTotal)}',
    if (visit.pendingAmount > 0) ...[
      if (visit.totalPaid > 0) 'Paid: ${money(visit.totalPaid)}',
      'Pending: ${money(visit.pendingAmount)}',
    ],
    'See you again soon!',
  ].join('\n');
}

/// Draws the receipt of [visit]. The fonts come from the app's assets, because
/// the ones every PDF reader has don't include ₹.
Future<Uint8List> buildReceiptPdf({
  required Visit visit,
  required Brand brand,
  required ByteData regular,
  required ByteData bold,
  Uint8List? logo,
}) {
  final colour = PdfColor.fromInt(brand.primary);
  const grey = PdfColors.grey700;
  const small = pw.TextStyle(fontSize: 9, color: grey);
  final strong = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  String date(String iso) => AppFormatters.formatDate(DateTime.parse(iso));
  final payments = visit.payments.where((p) => !p.isCancelled).toList();

  pw.Widget cell(String text, {pw.TextStyle? style, bool right = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
    child: pw.Text(text, style: style, textAlign: right ? pw.TextAlign.right : null),
  );

  pw.TableRow service(VisitService s) => pw.TableRow(
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
    ),
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 4),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(s.serviceNameSnapshot),
            if ((s.serviceTypeNameSnapshot ?? '').isNotEmpty)
              pw.Text(s.serviceTypeNameSnapshot!, style: small),
          ],
        ),
      ),
      cell('${s.quantity}', right: true),
      cell(money(s.price), right: true),
      cell(money(s.total), right: true),
    ],
  );

  final headStyle = pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold);
  final document = pw.Document(title: 'Receipt ${visit.id}', author: brand.name)
    ..addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        theme: pw.ThemeData.withFont(base: pw.Font.ttf(regular), bold: pw.Font.ttf(bold)).copyWith(
          defaultTextStyle: pw.TextStyle(
            font: pw.Font.ttf(regular),
            fontBold: pw.Font.ttf(bold),
            fontSize: 10,
          ),
        ),
        footer: (context) => context.pagesCount == 1
            ? pw.SizedBox()
            : pw.Align(
                alignment: pw.Alignment.centerRight,
                child: pw.Text('Page ${context.pageNumber} of ${context.pagesCount}', style: small),
              ),
        build: (_) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (logo != null) ...[
                pw.Image(pw.MemoryImage(logo), width: 48, height: 48),
                pw.SizedBox(width: 10),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      brand.name,
                      style: pw.TextStyle(
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                        color: colour,
                      ),
                    ),
                    if (brand.address.isNotEmpty) pw.Text(brand.address, style: small),
                    if (brand.phone.isNotEmpty) pw.Text('Phone: ${brand.phone}', style: small),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Text('RECEIPT', style: strong.copyWith(fontSize: 13)),
            ],
          ),
          pw.Divider(color: colour, height: 20),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('For', style: small),
                    pw.Text(visit.customerName ?? '', style: strong),
                    if ((visit.customerPhone ?? '').isNotEmpty) pw.Text(visit.customerPhone!),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Bill no. ${visit.id}', style: strong),
                  pw.Text(date(visit.visitDate)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Table(
            columnWidths: const {
              0: pw.FlexColumnWidth(5),
              1: pw.FlexColumnWidth(1.2),
              2: pw.FlexColumnWidth(2.2),
              3: pw.FlexColumnWidth(2.4),
            },
            children: [
              pw.TableRow(
                repeat: true,
                decoration: pw.BoxDecoration(color: colour),
                children: [
                  cell('Service', style: headStyle),
                  cell('Qty', style: headStyle, right: true),
                  cell('Price', style: headStyle, right: true),
                  cell('Amount', style: headStyle, right: true),
                ],
              ),
              for (final s in visit.services) service(s),
            ],
          ),
          if (visit.hasPackage)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6, left: 4),
              child: pw.Text(
                'Package: ${visit.packageNameSnapshot ?? 'Package'}'
                '${(visit.packageDiscount ?? 0) > 0 ? ', saving ${money(visit.packageDiscount!)}' : ''}',
                style: small,
              ),
            ),
          pw.SizedBox(height: 10),
          for (final (label, value) in receiptAmounts(visit))
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2, horizontal: 4),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.SizedBox(width: 90, child: pw.Text(label, style: _amountStyle(label))),
                  pw.SizedBox(
                    width: 90,
                    child: pw.Text(
                      value,
                      style: _amountStyle(label),
                      textAlign: pw.TextAlign.right,
                    ),
                  ),
                ],
              ),
            ),
          if (payments.isNotEmpty) ...[
            pw.SizedBox(height: 14),
            pw.Text('Payments', style: strong),
            pw.SizedBox(height: 4),
            for (final p in payments)
              pw.Text('${date(p.paymentDate)}   ${p.paymentMethod.label}   ${money(p.amount)}'),
          ],
          pw.SizedBox(height: 20),
          pw.Center(
            child: pw.Text(
              'Thank you for visiting ${brand.name}!',
              style: const pw.TextStyle(color: grey),
            ),
          ),
        ],
      ),
    );
  return document.save();
}

pw.TextStyle? _amountStyle(String label) => switch (label) {
  'Total' => pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
  'Balance due' => pw.TextStyle(fontWeight: pw.FontWeight.bold),
  _ => null,
};
