import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/l10n/l10n.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/formatters.dart';
import 'brand_pdf.dart';

String _discountLabel(Visit visit) =>
    visit.couponCode == null ? 'Discount' : 'Discount (${visit.couponCode})';

/// The amounts under a bill's services, as label and value. They always add up:
/// the total less what was paid and written off is the balance.
List<(String, String)> receiptAmounts(Visit visit) {
  final writtenOff = visit.finalTotal - visit.totalPaid - visit.pendingAmount;
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  return [
    if (visit.discountAmount > 0 || visit.rewardUsed > 0) ('Subtotal', money(visit.subtotal)),
    if (visit.discountAmount > 0) (_discountLabel(visit), '- ${money(visit.discountAmount)}'),
    if (visit.rewardUsed > 0) ('Loyalty reward', '- ${money(visit.rewardUsed)}'),
    ('Total', money(visit.finalTotal)),
    ('Paid', money(visit.totalPaid)),
    if (writtenOff >= 0.01) ('Written off', money(writtenOff)),
    ('Balance due', money(visit.pendingAmount)),
  ];
}

/// The message sent after the PDF of a bill. It can be sent long after the visit,
/// so it gives the date. WhatsApp shows what is between stars in bold.
String billMessage(Visit visit, String parlourName) {
  final customer = (visit.customerName ?? '').trim();
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  return [
    '✨ *$parlourName* ✨',
    '',
    customer.isEmpty
        ? '${tr('Hi! Thank you for visiting us. It was lovely to have you!')} 💖'
        : '${tr('Hi {customer}! Thank you for visiting us. It was lovely to have you!',
            {'customer': customer})} 💖',
    '',
    '🧾 *${tr('Your visit on {date}',
        {'date': AppFormatters.formatDate(DateTime.parse(visit.visitDate))})}*',
    for (final s in visit.services)
      '💅 ${s.serviceNameSnapshot}${s.quantity > 1 ? ' ×${s.quantity}' : ''} — ${money(s.total)}',
    for (final p in visit.products)
      '🛍️ ${p.name}${p.quantity > 1 ? ' ×${p.quantity}' : ''} — ${money(p.total)}',
    '',
    if (visit.discountAmount > 0)
      visit.couponCode == null
          ? '🎉 ${tr('Discount')}: ${money(visit.discountAmount)}'
          : '🎉 ${tr('Discount ({code}): {amount}',
              {'code': visit.couponCode, 'amount': money(visit.discountAmount)})}',
    if (visit.rewardUsed > 0) '🎁 ${tr('Loyalty reward')}: ${money(visit.rewardUsed)}',
    visit.gstTotal > 0
        ? '💰 *${tr('Total: {total} (with {gst} GST)',
            {'total': money(visit.finalTotal), 'gst': money(visit.gstTotal)})}*'
        : '💰 *${tr('Total')}: ${money(visit.finalTotal)}*',
    if (visit.pendingAmount > 0) ...[
      if (visit.totalPaid > 0) '✅ ${tr('Paid')}: ${money(visit.totalPaid)}',
      '⏳ ${tr('Still to pay')}: ${money(visit.pendingAmount)}',
    ],
    if (visit.rewardEarned > 0 && visit.paymentStatus == PaymentStatus.paid) ...[
      '',
      '🎁 ${tr('You earned a reward of {amount} for a later visit.',
          {'amount': money(visit.rewardEarned)})}',
    ],
    '',
    '${tr('Stay beautiful, and see you again soon!')} 🌸',
  ].join('\n');
}

/// Draws the receipt of [visit], or its tax invoice when it is one. An invoice
/// shows [serviceCode], the SAC code of the services, unless it is empty. The
/// [links] at the end can be tapped.
Future<Uint8List> buildReceiptPdf(BrandPdf pdf, Visit visit,
    {String serviceCode = '', List<({String label, String url})> links = const []}) {
  final brand = pdf.brand;
  final colour = pdf.colour;
  const grey = PdfColors.grey700;
  const small = BrandPdf.small;
  final strong = pw.TextStyle(fontWeight: pw.FontWeight.bold);
  String money(double amount) => AppFormatters.formatCurrencyExact(amount);
  String date(String iso) => AppFormatters.formatDate(DateTime.parse(iso));
  final payments = visit.payments.where((p) => !p.isCancelled).toList();

  pw.Widget cell(String text, {pw.TextStyle? style, bool right = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 4),
    child: pw.Text(text, style: style, textAlign: right ? pw.TextAlign.right : null),
  );

  pw.TableRow item(String name, String? detail, int quantity, double price, double total) =>
      pw.TableRow(
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
    ),
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(name),
            if ((detail ?? '').isNotEmpty) pw.Text(detail!, style: small),
          ],
        ),
      ),
      cell('$quantity', right: true),
      cell(money(price), right: true),
      cell(money(total), right: true),
    ],
  );

  final headStyle = pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold);
  return pdf.build(
    title: visit.isInvoice ? 'TAX INVOICE' : 'BILL',
    documentTitle: visit.isInvoice ? 'Invoice ${visit.invoiceNumber}' : 'Bill ${visit.id}',
    gstNumber: visit.gstNumber,
    content: [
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
              pw.Text(
                visit.isInvoice ? 'Invoice no. ${visit.invoiceNumber}' : 'Bill no. ${visit.id}',
                style: strong,
              ),
              pw.Text(date(visit.visitDate)),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 16),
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
              cell(visit.products.isEmpty ? 'Service' : 'Item', style: headStyle),
              cell('Qty', style: headStyle, right: true),
              cell('Price', style: headStyle, right: true),
              cell('Amount', style: headStyle, right: true),
            ],
          ),
          for (final s in visit.services)
            item(
              s.serviceNameSnapshot,
              [
                s.serviceTypeNameSnapshot ?? '',
                if (visit.isInvoice && serviceCode.isNotEmpty) 'SAC $serviceCode',
                if (visit.isInvoice) 'GST ${plainNumber(s.gstRate ?? 0)}%',
              ].where((t) => t.isNotEmpty).join(', '),
              s.quantity,
              s.price,
              s.total,
            ),
          for (final p in visit.products)
            item(
              p.name,
              visit.isInvoice ? 'GST ${plainNumber(p.gstRate ?? 0)}%' : null,
              p.quantity,
              p.price,
              p.total,
            ),
        ],
      ),
      if (visit.hasPackage)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8, left: 4),
          child: pw.Text(
            'Package: ${visit.packageNameSnapshot ?? 'Package'}'
            '${(visit.packageDiscount ?? 0) > 0 ? ', saving ${money(visit.packageDiscount!)}' : ''}',
            style: small,
          ),
        ),
      pw.SizedBox(height: 12),
      for (final (label, value) in receiptAmounts(visit))
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.SizedBox(width: 90, child: pw.Text(label, style: _amountStyle(label))),
              pw.SizedBox(
                width: 90,
                child: pw.Text(value, style: _amountStyle(label), textAlign: pw.TextAlign.right),
              ),
            ],
          ),
        ),
      if (visit.isInvoice) ...[
        pw.SizedBox(height: 12),
        pw.Text('GST in the total', style: strong),
        pw.SizedBox(height: 4),
        pw.Table(
          children: [
            pw.TableRow(
              children: [
                for (final head in ['Rate', 'Taxable value', 'CGST', 'SGST', 'Total'])
                  pw.Text(head, style: small, textAlign: head == 'Rate' ? null : pw.TextAlign.right),
              ],
            ),
            for (final part in visit.gst)
              pw.TableRow(
                children: [
                  pw.Text(part.rateLabel),
                  for (final amount in [part.taxable, part.cgst, part.sgst, part.total])
                    pw.Text(money(amount), textAlign: pw.TextAlign.right),
                ],
              ),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text('Prices include GST. CGST and SGST are half of the rate each.', style: small),
      ],
      if (payments.isNotEmpty) ...[
        pw.SizedBox(height: 16),
        pw.Text('Payments', style: strong),
        pw.SizedBox(height: 4),
        for (final p in payments)
          pw.Text('${date(p.paymentDate)}   ${p.label}   ${money(p.amount)}'),
      ],
      if (visit.isInvoice) ...[
        pw.SizedBox(height: 28),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text('Authorised signatory, ${brand.name}', style: small),
        ),
      ],
      pw.SizedBox(height: 24),
      pw.Center(
        child: pw.Text(
          'Thank you for visiting ${brand.name}!',
          style: const pw.TextStyle(color: grey),
        ),
      ),
      for (final link in links)
        pw.Padding(
          padding: const pw.EdgeInsets.only(top: 8),
          child: pw.Center(
            child: pw.UrlLink(
              destination: link.url,
              child: pw.Text(
                link.label,
                style: pw.TextStyle(color: colour, decoration: pw.TextDecoration.underline),
              ),
            ),
          ),
        ),
    ],
  );
}

pw.TextStyle? _amountStyle(String label) => switch (label) {
  'Total' => pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
  'Balance due' => pw.TextStyle(fontWeight: pw.FontWeight.bold),
  _ => null,
};
