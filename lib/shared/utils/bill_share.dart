import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/services/phone_service.dart';
import 'bill_receipt.dart';
import 'brand_pdf.dart';
import 'whatsapp_share.dart';
import '../widgets/load_and_save.dart';

/// Lets the user send a saved bill as a message or as a PDF receipt.
Future<void> showShareBill(BuildContext context, int visitId) async {
  final asPdf = await showModalBottomSheet<bool>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.chat_rounded),
            title: Text(tr('Send as a Message')),
            onTap: () => Navigator.pop(ctx, false),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_rounded),
            title: Text(tr('Send as a PDF')),
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    ),
  );
  if (asPdf == null || !context.mounted) return;

  final settings = context.read<SettingsProvider>();
  final brand = settings.brand;
  final messenger = ScaffoldMessenger.of(context);
  try {
    // Read again, so the payments are the latest.
    final Visit? visit = await context.read<VisitProvider>().getVisit(visitId);
    if (visit == null) throw StateError('Visit not found');
    if (!asPdf) {
      if (!context.mounted) return;
      await WhatsAppShare.previewAndSend(
        context,
        title: tr('Share Bill'),
        message: billMessage(visit, brand.name),
        phone: visit.customerPhone,
      );
      return;
    }
    final pdf = await inEnglish(() async => buildReceiptPdf(await BrandPdf.load(brand), visit,
        serviceCode: settings.gst.serviceCode));
    if (await PhoneService()
        .sendOnWhatsApp(visit.customerPhone,
            business: settings.usesWhatsAppBusiness, pdf: pdf, pdfName: 'Bill-$visitId.pdf')) {
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(pdf, mimeType: 'application/pdf')],
        fileNameOverrides: ['Bill-$visitId.pdf'],
        subject: tr('{brand} bill', {'brand': brand.name}),
      ),
    );
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    messenger.say(tr('The bill could not be shared. Please try again.'));
  }
}
