import 'dart:async';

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

/// Lets the user send a saved bill as a PDF, with the links they tick and, if
/// they want, a message. In WhatsApp the message follows when they come back.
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
    final chosen = await showAppSheet<Set<BillLink>>(
      context,
      title: tr('Share Bill'),
      builder: (_) => _ShareBill(settings: settings, offered: offered, wasAsked: wasAsked),
    );
    if (chosen == null || !context.mounted) return;
    final links = [for (final l in BillLink.values) if (chosen.contains(l)) l];
    // The ticks decide about these, not the message footer.
    final footer = brand.footer.difference({for (final l in offered) l.detail});

    String? text;
    if (settings.sendsBillMessage) {
      text = await showMessageSheet(
        context,
        title: tr('Share Bill'),
        subtitle: tr('The PDF opens first. Send it, then come back to this app: '
            'the message opens next, ready to send.'),
        message: [
          billMessage(visit, brand.name),
          if (links.isNotEmpty) '',
          for (final l in links) l.message(l.url(settings)),
        ].join('\n'),
        footer: footer,
      );
      if (text == null) return;
      if (text.isEmpty) text = null;
    }
    final back = _ComingBack();
    try {
      final shared = await _sharePdf(settings, visit, links, footer, text);
      if (shared == _Shared.nothing) return;
      if (links.contains(BillLink.review)) {
        await ReminderDao().insertReminder(Reminder(
          customerId: visit.customerId,
          reminderDate: DateTime.now().toIso8601String(),
          status: ReminderStatus.opened,
          type: ReminderType.review,
          reason: 'Google review request',
        ));
      }
      if (text == null || shared == _Shared.withMessage) return;
      await back.done;
      await WhatsAppShare.send(text,
          settings: settings, phone: shared == _Shared.inChat ? visit.customerPhone : null);
    } finally {
      back.dispose();
    }
  } catch (e) {
    debugPrint('Sharing a bill failed: $e');
    messenger.say(tr('The bill could not be shared. Please try again.'));
  }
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
Future<_Shared> _sharePdf(SettingsProvider settings, Visit visit, List<BillLink> links,
    Set<ContactDetail> footer, String? text) async {
  final brand = settings.brand.copyWith(footer: footer);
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

/// Tells when the user is back in this app after another one was opened. Make it
/// before opening the other app.
class _ComingBack {
  final _done = Completer<void>();
  bool _left = false;
  late final _listener = AppLifecycleListener(onStateChange: (state) {
    if (state != AppLifecycleState.resumed) {
      _left = true;
    } else if (_left && !_done.isCompleted) {
      _done.complete();
    }
  });

  _ComingBack() {
    _listener; // starts listening
  }

  Future<void> get done => _done.future;
  void dispose() => _listener.dispose();
}

/// Closes with the links to send. Every tick is remembered at once.
class _ShareBill extends StatefulWidget {
  final SettingsProvider settings;
  final Set<BillLink> offered;

  /// Whether this customer was already asked for a review.
  final bool wasAsked;

  const _ShareBill({required this.settings, required this.offered, required this.wasAsked});

  @override
  State<_ShareBill> createState() => _ShareBillState();
}

class _ShareBillState extends State<_ShareBill> {
  SettingsProvider get _settings => widget.settings;
  late bool _message = _settings.sendsBillMessage;

  /// All remembered links, also those not offered now. Before a first choice
  /// the message footer decides.
  late final _chosen = {
    for (final l in BillLink.values)
      if (_settings.billLinks?.contains(l.name) ?? _settings.brand.footer.contains(l.detail)) l,
  };

  bool _isAsked(BillLink link) => link == BillLink.review && widget.wasAsked;

  void _toggle(BillLink link, bool on) {
    setState(() => on ? _chosen.add(link) : _chosen.remove(link));
    trySave(context, () => _settings.setBillLinks([for (final l in _chosen) l.name]));
  }

  void _toggleMessage(bool on) {
    setState(() => _message = on);
    trySave(context, () => _settings.setSendsBillMessage(on));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(tr('The bill is sent as a PDF. Tick what goes with it.'), style: context.text.body),
      const SizedBox(height: AppSpace.s),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        secondary: const Icon(Icons.chat_rounded),
        title: Text(tr('Message')),
        value: _message,
        onChanged: (on) => _toggleMessage(on!),
      ),
      for (final link in BillLink.values)
        if (widget.offered.contains(link))
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            secondary: Icon(link.icon),
            title: Text(link.title),
            subtitle: _isAsked(link) ? Text(tr('This customer was already asked.')) : null,
            value: !_isAsked(link) && _chosen.contains(link),
            onChanged: _isAsked(link) ? null : (on) => _toggle(link, on!),
          ),
      if (widget.offered.isEmpty)
        Text(
          tr('To send your Instagram, Google profile or a review request with a bill, '
              'add the links in Settings.'),
          style: context.text.label,
        ),
      const SizedBox(height: AppSpace.l),
      ElevatedButton.icon(
        onPressed: () => Navigator.pop(context, {
          for (final l in _chosen)
            if (widget.offered.contains(l) && !_isAsked(l)) l,
        }),
        icon: Icon(_message ? Icons.arrow_forward_rounded : Icons.picture_as_pdf_rounded, size: 20),
        // With a message, it is checked first.
        label: Text(_message ? tr('Continue') : tr('Share on WhatsApp')),
      ),
    ],
  );
}
