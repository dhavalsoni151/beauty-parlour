import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/brand.dart';
import '../../core/models/reminder_models.dart';
import '../../core/models/visit_models.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/services/phone_service.dart';
import '../../core/theme/app_theme.dart';
import '../widgets/design.dart';
import '../widgets/load_and_save.dart';
import 'bill_receipt.dart';
import 'brand_pdf.dart';
import 'whatsapp_share.dart';

/// A link of the parlour that can go with a bill. The names are stored.
enum BillLink {
  instagram(Icons.camera_alt_rounded, ContactDetail.instagram),
  googleProfile(Icons.map_rounded, ContactDetail.mapLink),
  review(Icons.star_rounded, null);

  const BillLink(this.icon, this.detail);
  final IconData icon;

  /// The same detail in the message footer, if it can be there.
  final ContactDetail? detail;

  String get title => switch (this) {
    instagram => tr('Instagram'),
    googleProfile => tr('Google Profile'),
    review => tr('Ask for a Review'),
  };

  /// Empty when the parlour hasn't filled it in.
  String url(SettingsProvider settings) => switch (this) {
    instagram => settings.brand.instagramLink,
    googleProfile => settings.brand.mapLink,
    review => settings.reviewLink,
  };

  String message(String url) => switch (this) {
    instagram => tr('Follow us on Instagram: {link}', {'link': url}),
    googleProfile => tr('Find us on Google: {link}', {'link': url}),
    review => tr('Please leave us a review: {link}', {'link': url}),
  };

  /// PDFs are in English.
  String pdfLabel(Brand brand) => switch (this) {
    instagram => 'Follow us on Instagram: ${brand.instagram}',
    googleProfile => 'Find us on Google',
    review => 'Please leave us a review',
  };
}

/// Lets the user send a saved bill as a message or as a PDF receipt, with the
/// links they tick.
Future<void> showShareBill(BuildContext context, int visitId) async {
  final settings = context.read<SettingsProvider>();
  final visits = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final brand = settings.brand;
  try {
    // Read again, so the payments are the latest.
    final Visit? visit = await visits.getVisit(visitId);
    if (visit == null) throw StateError('Visit not found');
    final offered = {for (final l in BillLink.values) if (l.url(settings).isNotEmpty) l};
    final wasAsked = offered.contains(BillLink.review) &&
        (await ReminderDao().lastSent(ReminderType.review)).containsKey(visit.customerId);
    if (!context.mounted) return;
    final saved = settings.billLinks;
    final choice = await showAppSheet<({bool asPdf, Set<BillLink> links})>(
      context,
      title: tr('Share Bill'),
      builder: (_) => _ShareBill(
        offered: offered,
        wasAsked: wasAsked,
        chosen: {
          for (final l in offered)
            if (saved?.contains(l.name) ?? brand.footer.contains(l.detail)) l,
        },
      ),
    );
    if (choice == null || !context.mounted) return;
    // One that was only not offered this time stays chosen for the next bill.
    await settings.setBillLinks([
      for (final l in BillLink.values)
        if (choice.links.contains(l) || (!offered.contains(l) && (saved?.contains(l.name) ?? false)))
          l.name,
    ]);
    final links = [
      for (final l in BillLink.values)
        if (choice.links.contains(l) && !(l == BillLink.review && wasAsked)) l,
    ];
    // The ticks decide about these, not the message footer.
    final footer = brand.footer.difference({for (final l in offered) l.detail});

    if (!context.mounted) return;
    final shared = choice.asPdf
        ? await _sharePdf(settings, visit, links, footer)
        : await WhatsAppShare.previewAndSend(
            context,
            title: tr('Share Bill'),
            message: [
              billMessage(visit, brand.name),
              if (links.isNotEmpty) '',
              for (final l in links) l.message(l.url(settings)),
            ].join('\n'),
            phone: visit.customerPhone,
            footer: footer,
          );
    if (shared && links.contains(BillLink.review)) {
      await ReminderDao().insertReminder(Reminder(
        customerId: visit.customerId,
        reminderDate: DateTime.now().toIso8601String(),
        status: ReminderStatus.opened,
        type: ReminderType.review,
        reason: 'Google review request',
      ));
    }
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    messenger.say(tr('The bill could not be shared. Please try again.'));
  }
}

/// Returns false if the user backed out.
Future<bool> _sharePdf(SettingsProvider settings, Visit visit, List<BillLink> links,
    Set<ContactDetail> footer) async {
  final brand = settings.brand.copyWith(footer: footer);
  final name = 'Bill-${visit.id}.pdf';
  final pdf = await inEnglish(() async => buildReceiptPdf(await BrandPdf.load(brand), visit,
      serviceCode: settings.gst.serviceCode,
      links: [for (final l in links) (label: l.pdfLabel(brand), url: l.url(settings))]));
  if (await PhoneService().sendOnWhatsApp(visit.customerPhone,
      business: settings.usesWhatsAppBusiness, pdf: pdf, pdfName: name)) {
    return true;
  }
  final result = await SharePlus.instance.share(
    ShareParams(
      files: [XFile.fromData(pdf, mimeType: 'application/pdf')],
      fileNameOverrides: [name],
      subject: tr('{brand} bill', {'brand': brand.name}),
    ),
  );
  return result.status != ShareResultStatus.dismissed;
}

/// Closes with how to send the bill and which links to add.
class _ShareBill extends StatefulWidget {
  final Set<BillLink> offered;
  final Set<BillLink> chosen;

  /// Whether this customer was already asked for a review.
  final bool wasAsked;

  const _ShareBill({required this.offered, required this.chosen, required this.wasAsked});

  @override
  State<_ShareBill> createState() => _ShareBillState();
}

class _ShareBillState extends State<_ShareBill> {
  late final _chosen = {...widget.chosen};

  void _send(bool asPdf) => Navigator.pop(context, (asPdf: asPdf, links: _chosen));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (widget.offered.isEmpty)
        Text(
          tr('To send your Instagram, Google profile or a review request with a bill, '
              'add the links in Settings.'),
          style: context.text.label,
        )
      else ...[
        Text(tr('Send with the Bill'), style: context.text.heading),
        for (final link in BillLink.values)
          if (widget.offered.contains(link)) _tick(link),
      ],
      const SizedBox(height: AppSpace.l),
      ElevatedButton.icon(
        onPressed: () => _send(false),
        icon: const Icon(Icons.chat_rounded, size: 20),
        label: Text(tr('Send as a Message')),
      ),
      const SizedBox(height: AppSpace.s),
      OutlinedButton.icon(
        onPressed: () => _send(true),
        icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
        label: Text(tr('Send as a PDF')),
      ),
    ],
  );

  Widget _tick(BillLink link) {
    final isDone = link == BillLink.review && widget.wasAsked;
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      secondary: Icon(link.icon),
      title: Text(link.title),
      subtitle: isDone ? Text(tr('This customer was already asked.')) : null,
      value: !isDone && _chosen.contains(link),
      onChanged: isDone
          ? null
          : (on) => setState(() => on! ? _chosen.add(link) : _chosen.remove(link)),
    );
  }
}
