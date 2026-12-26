import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import 'bill_receipt.dart';
import 'whatsapp_share.dart';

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
            title: const Text('Send as a Message'),
            onTap: () => Navigator.pop(ctx, false),
          ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_rounded),
            title: const Text('Send a PDF Receipt'),
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    ),
  );
  if (asPdf == null || !context.mounted) return;

  final brand = context.read<SettingsProvider>().brand;
  final messenger = ScaffoldMessenger.of(context);
  try {
    // Read again, so the payments are the latest.
    final Visit? visit = await context.read<VisitProvider>().getVisit(visitId);
    if (visit == null) throw StateError('Visit not found');
    if (!asPdf) {
      if (!context.mounted) return;
      await WhatsAppShare.previewAndSend(
        context,
        title: 'Share Bill',
        message: billMessage(visit, brand.name),
      );
      return;
    }
    final logo = brand.logoAsset;
    final pdf = await buildReceiptPdf(
      visit: visit,
      brand: brand,
      regular: await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
      bold: await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
      logo: logo == null ? null : (await rootBundle.load(logo)).buffer.asUint8List(),
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(pdf, mimeType: 'application/pdf')],
        fileNameOverrides: ['Receipt-$visitId.pdf'],
        subject: '${brand.name} receipt',
      ),
    );
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    messenger.showSnackBar(
      const SnackBar(content: Text('The bill could not be shared. Please try again.')),
    );
  }
}
