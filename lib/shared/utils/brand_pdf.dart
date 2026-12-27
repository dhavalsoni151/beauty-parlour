import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/models/brand.dart';
import '../../core/theme/app_theme.dart';

/// The parlour's name, logo and colour, and the fonts, for the app's PDFs. The
/// fonts come from the app's assets, because the ones every PDF reader has
/// don't include ₹.
class BrandPdf {
  final Brand brand;
  final pw.Font _regular;
  final pw.Font _bold;
  final Uint8List? _logo;

  BrandPdf(this.brand, {required ByteData regular, required ByteData bold, this._logo})
    : _regular = pw.Font.ttf(regular),
      _bold = pw.Font.ttf(bold);

  static Future<BrandPdf> load(Brand brand) async {
    final asset = brand.logoAsset;
    return BrandPdf(
      brand,
      regular: await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
      bold: await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
      logo: brand.logo ??
          (asset == null ? null : (await rootBundle.load(asset)).buffer.asUint8List()),
    );
  }

  static const small = pw.TextStyle(fontSize: 9, color: PdfColors.grey700);

  PdfColor get colour =>
      PdfColor.fromInt(BrandPalette.of(Color(brand.primary)).color.toARGB32());

  /// Lays [content] out under the parlour's details and [title], over as many
  /// pages as it needs.
  Future<Uint8List> build({
    required String title,
    required String documentTitle,
    String? gstNumber,
    required List<pw.Widget> content,
  }) {
    final document = pw.Document(title: documentTitle, author: brand.name)
      ..addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a5,
          margin: const pw.EdgeInsets.all(24),
          theme: pw.ThemeData.withFont(base: _regular, bold: _bold).copyWith(
            defaultTextStyle: pw.TextStyle(font: _regular, fontBold: _bold, fontSize: 10),
          ),
          footer: (context) => context.pagesCount == 1
              ? pw.SizedBox()
              : pw.Align(
                  alignment: pw.Alignment.centerRight,
                  child: pw.Text(
                    'Page ${context.pageNumber} of ${context.pagesCount}',
                    style: small,
                  ),
                ),
          build: (_) => [_header(title, gstNumber), pw.Divider(color: colour, height: 20), ...content],
        ),
      );
    return document.save();
  }

  pw.Widget _header(String title, String? gstNumber) => pw.Row(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      if (_logo != null) ...[
        pw.Image(pw.MemoryImage(_logo), width: 48, height: 48),
        pw.SizedBox(width: 12),
      ],
      pw.Expanded(
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              brand.name,
              style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold, color: colour),
            ),
            if (brand.address.isNotEmpty) pw.Text(brand.address, style: small),
            if (brand.phone.isNotEmpty) pw.Text('Phone: ${brand.phone}', style: small),
            if (gstNumber != null) pw.Text('GSTIN: $gstNumber', style: small),
            // The address and phone are always shown, the others when chosen.
            for (final detail in const [ContactDetail.instagram, ContactDetail.website])
              if (brand.footer.contains(detail) && brand.contact(detail).isNotEmpty)
                pw.Text('${detail.label}: ${brand.contact(detail)}', style: small),
          ],
        ),
      ),
      pw.SizedBox(width: 12),
      pw.Text(title, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
    ],
  );
}
