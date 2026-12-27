import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/customer_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/utils/formatters.dart';
import '../../shared/utils/brand_pdf.dart';
import '../../shared/widgets/load_and_save.dart';

/// A category with its services, grouped by service type. Those without a type
/// come first, under an empty name.
typedef PriceSection = ({String category, Map<String, List<Service>> groups});

/// The active services of [categories], in the order set for them.
Future<List<PriceSection>> loadPriceSections(List<Category> categories) async {
  final sections = <PriceSection>[];
  for (final category in categories) {
    final services = await ServiceDao().getServices(categoryId: category.id);
    // Favourites are listed first for billing, but not for customers.
    final direct = services.where((s) => s.serviceTypeId == null).toList();
    final typed = [
      // Billing offers active services of an inactive type, so they are listed.
      for (final type in await ServiceTypeDao().getForCategory(category.id!))
        (type.name, services.where((s) => s.serviceTypeId == type.id).toList()),
    ];
    final groups = {
      if (direct.isNotEmpty) '': direct,
      for (final (name, list) in typed)
        if (list.isNotEmpty) name: list,
    };
    for (final list in groups.values) {
      list.sort((a, b) {
        final order = a.displayOrder.compareTo(b.displayOrder);
        return order != 0 ? order : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    }
    if (groups.isNotEmpty) sections.add((category: category.name, groups: groups));
  }
  return sections;
}

Future<Uint8List> buildPriceListPdf(BrandPdf pdf, List<PriceSection> sections, DateTime date) =>
    pdf.build(
      title: 'PRICE LIST',
      documentTitle: 'Price list',
      content: [
        for (final section in sections) ...[
          pw.Container(
            width: double.infinity,
            margin: const pw.EdgeInsets.only(top: 6, bottom: 2),
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6),
            color: pdf.colour,
            child: pw.Text(
              section.category,
              style: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold),
            ),
          ),
          for (final MapEntry(key: type, value: services) in section.groups.entries) ...[
            if (type.isNotEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 6, left: 6),
                child: pw.Text(type, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              ),
            for (final service in services)
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300, width: 0.5)),
                ),
                child: pw.Row(
                  children: [
                    pw.Expanded(child: pw.Text(service.name)),
                    pw.SizedBox(width: 10),
                    pw.Text(AppFormatters.formatCurrencyExact(service.defaultPrice)),
                  ],
                ),
              ),
          ],
        ],
        pw.SizedBox(height: 12),
        pw.Text('Prices as of ${AppFormatters.formatDate(date)}', style: BrandPdf.small),
      ],
    );

/// Lets the user choose which of [categories] go on a price list, then shares
/// it as a PDF.
Future<void> showSharePriceList(BuildContext context, List<Category> categories) async {
  final offered = [for (final c in categories) if (c.isActive && c.serviceCount > 0) c];
  final messenger = ScaffoldMessenger.of(context);
  if (offered.isEmpty) {
    messenger.say(tr('There are no active services to list.'));
    return;
  }
  final chosen = await showDialog<List<Category>>(
    context: context,
    builder: (_) => _ChooseCategories(offered),
  );
  if (chosen == null || !context.mounted) return;
  final brand = context.read<SettingsProvider>().brand;
  await trySave(context, () => inEnglish(() async {
    final now = DateTime.now();
    final pdf =
        await buildPriceListPdf(await BrandPdf.load(brand), await loadPriceSections(chosen), now);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(pdf, mimeType: 'application/pdf')],
        fileNameOverrides: ['Price-List-${isoDate(now)}.pdf'],
        subject: '${brand.name} price list',
      ),
    );
  }), failure: tr('The price list could not be shared. Please try again.'));
}

class _ChooseCategories extends StatefulWidget {
  final List<Category> categories;
  const _ChooseCategories(this.categories);

  @override
  State<_ChooseCategories> createState() => _ChooseCategoriesState();
}

class _ChooseCategoriesState extends State<_ChooseCategories> {
  late final _chosen = {...widget.categories};

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(tr('Share Price List')),
    content: SizedBox(
      width: 400,
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final c in widget.categories)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(c.name),
              value: _chosen.contains(c),
              onChanged: (on) => setState(() => on! ? _chosen.add(c) : _chosen.remove(c)),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Cancel'))),
      ElevatedButton(
        onPressed: _chosen.isEmpty
            ? null
            : () => Navigator.pop(context, widget.categories.where(_chosen.contains).toList()),
        child: Text(tr('Share PDF')),
      ),
    ],
  );
}
