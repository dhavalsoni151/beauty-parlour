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
    instagram => '📸 ${tr('Follow us on Instagram: {link}', {'link': url})}',
    googleProfile => '📍 ${tr('Find us on Google: {link}', {'link': url})}',
    review => '⭐ ${tr('Loved your visit? Please leave us a review: {link}', {'link': url})}',
  };

  /// PDFs are in English.
  String pdfLabel(Brand brand) => switch (this) {
    instagram => 'Follow us on Instagram: ${brand.instagram}',
    googleProfile => 'Find us on Google',
    review => 'Please leave us a review',
  };
}

/// Opens WhatsApp with the PDF of a saved bill. A message to send after it is
/// then waiting in this app: WhatsApp doesn't take both at once.
Future<void> showShareBill(BuildContext context, int visitId) async {
  if (_isOpening) return; // a second tap
  final settings = context.read<SettingsProvider>();
  final visits = context.read<VisitProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final brand = settings.brand;
  try {
    // Read again, so the payments are the latest.
    final Visit? visit;
    final _Shared shared;
    final Set<BillLink> offered;
    final bool wasAsked;
    final _BillText text;
    var isAskedNow = false;
    _isOpening = true;
    try {
      visit = await visits.getVisit(visitId);
      if (visit == null) throw StateError('Visit not found');
      offered = {for (final l in BillLink.values) if (l.url(settings).isNotEmpty) l};
      wasAsked = offered.contains(BillLink.review) &&
          (await ReminderDao().lastSent(ReminderType.review)).containsKey(visit.customerId);
      if (wasAsked) offered.remove(BillLink.review);
      // The links remembered from the last bill. Before a first choice the
      // message footer decides.
      final links = {
        for (final l in offered)
          if (settings.billLinks?.contains(l.name) ?? brand.footer.contains(l.detail)) l,
      };
      // The ticks decide about these, not the message footer.
      final ownFooter = brand.copyWith(
          footer: brand.footer.difference({for (final l in offered) l.detail}));
      text = _BillText(
        ownFooter.withFooter(billMessage(visit, brand.name)),
        {for (final l in offered) l: l.message(l.url(settings))},
        links,
      );
      shared = await _sharePdf(settings, ownFooter, visit, links, text.whole);
      if (shared == _Shared.nothing) return;
      isAskedNow = links.contains(BillLink.review);
      if (isAskedNow) await _recordReview(visit.customerId);
    } finally {
      _isOpening = false;
    }
    if (shared == _Shared.withMessage || !context.mounted) return;

    // Opens behind WhatsApp, so it is waiting when the user comes back.
    final chosen = await showAppSheet<({String text, bool asksReview})>(
      context,
      title: tr('Now Send the Message'),
      builder: (_) => _BillMessage(settings: settings, text: text, wasAsked: wasAsked),
    );
    if (chosen == null || chosen.text.isEmpty) return;
    final isSent = await WhatsAppShare.send(chosen.text,
        settings: settings, phone: shared == _Shared.inChat ? visit.customerPhone : null);
    if (isSent && chosen.asksReview && !isAskedNow) await _recordReview(visit.customerId);
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    messenger.say(tr('The bill could not be shared. Please try again.'));
  }
}

/// Whether a PDF is being made and opened.
bool _isOpening = false;

Future<void> _recordReview(int customerId) => ReminderDao().insertReminder(Reminder(
  customerId: customerId,
  reminderDate: DateTime.now().toIso8601String(),
  status: ReminderStatus.opened,
  type: ReminderType.review,
  reason: 'Google review request',
));

/// The message about a bill, and the line of each link that can be added to it.
class _BillText {
  final String message;
  final Map<BillLink, String> lines;
  final Set<BillLink> chosen;
  const _BillText(this.message, this.lines, this.chosen);

  String get whole => [message, for (final l in chosen) lines[l]!].join('\n\n');
}

enum _Shared {
  nothing,

  /// The PDF is in the customer's chat, without the message.
  inChat,

  /// The PDF is in a WhatsApp chat the user chose, without the message.
  inOtherChat,

  /// In an app that takes a PDF and a message together, such as email.
  withMessage,
}

/// Shares the PDF. WhatsApp drops a message that comes with a PDF, so [text] only
/// goes along when the phone's share sheet is used, for the other apps there.
Future<_Shared> _sharePdf(SettingsProvider settings, Brand brand, Visit visit,
    Set<BillLink> links, String text) async {
  final name = 'Bill-${visit.id}.pdf';
  final pdf = await inEnglish(() async => buildReceiptPdf(await BrandPdf.load(brand), visit,
      serviceCode: settings.gst.serviceCode,
      links: [for (final l in links) (label: l.pdfLabel(brand), url: l.url(settings))]));
  if (await PhoneService().sendOnWhatsApp(visit.customerPhone,
      business: settings.usesWhatsAppBusiness, pdf: pdf, pdfName: name)) {
    return _Shared.inChat;
  }
  final result = await SharePlus.instance.share(
    ShareParams(
      text: text,
      files: [XFile.fromData(pdf, mimeType: 'application/pdf')],
      fileNameOverrides: [name],
      subject: tr('{brand} bill', {'brand': brand.name}),
    ),
  );
  if (result.status == ShareResultStatus.dismissed) return _Shared.nothing;
  // The chosen app, such as com.whatsapp.w4b.
  return result.raw.contains('com.whatsapp') ? _Shared.inOtherChat : _Shared.withMessage;
}

/// The message to send after the PDF. Every tick is remembered at once, and adds
/// or removes its line, so what was typed stays. Closes with the message.
class _BillMessage extends StatefulWidget {
  final SettingsProvider settings;
  final _BillText text;

  /// Whether this customer was asked for a review before this bill.
  final bool wasAsked;

  const _BillMessage({required this.settings, required this.text, required this.wasAsked});

  @override
  State<_BillMessage> createState() => _BillMessageState();
}

class _BillMessageState extends State<_BillMessage> {
  late final _text = TextEditingController(text: widget.text.whole);
  late final _chosen = {...widget.text.chosen};

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toggle(BillLink link, bool on) {
    final line = widget.text.lines[link]!;
    setState(() {
      on ? _chosen.add(link) : _chosen.remove(link);
      _text.text = on
          ? '${_text.text.trimRight()}\n\n$line'
          : _text.text.replaceAll('\n\n$line', '').replaceAll(line, '');
    });
    // One that isn't offered now stays chosen for the next bill.
    final settings = widget.settings;
    trySave(context, () => settings.setBillLinks([
      for (final l in BillLink.values)
        if (widget.text.lines.containsKey(l)
            ? _chosen.contains(l)
            : settings.billLinks?.contains(l.name) ?? false)
          l.name,
    ]));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('The PDF opened in WhatsApp. This message goes after it.'), style: context.text.body),
      for (final link in BillLink.values)
        if (widget.text.lines.containsKey(link))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(link.icon),
            title: Text(link.title),
            value: _chosen.contains(link),
            onChanged: (on) => _toggle(link, on!),
          )
        else if (link == BillLink.review && widget.wasAsked)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(link.icon),
            title: Text(link.title),
            subtitle: Text(tr('This customer was already asked.')),
            value: false,
            onChanged: null,
          ),
      if (widget.text.lines.isEmpty && !widget.wasAsked) ...[
        const SizedBox(height: AppSpace.s),
        Text(
          tr('To send your Instagram, Google profile or a review request with a bill, '
              'add the links in Settings.'),
          style: context.text.label,
        ),
      ],
      const SizedBox(height: AppSpace.m),
      TextField(
        controller: _text,
        minLines: 5,
        maxLines: 10,
        decoration: InputDecoration(labelText: tr('Message'), alignLabelWithHint: true),
      ),
      const SizedBox(height: AppSpace.l),
      ElevatedButton.icon(
        onPressed: () => Navigator.pop(context,
            (text: _text.text.trim(), asksReview: _chosen.contains(BillLink.review))),
        icon: const Icon(Icons.chat_rounded, size: 20),
        label: Text(tr('Send Message')),
      ),
      const SizedBox(height: AppSpace.xs),
      TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Not Now'))),
    ],
  );
}
