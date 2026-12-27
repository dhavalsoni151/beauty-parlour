import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/photo.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/photos.dart';
import 'before_after.dart';

/// Before and after photos on a bill. The customer is asked first.
class VisitPhotos extends StatefulWidget {
  final Visit visit;
  const VisitPhotos(this.visit, {super.key});

  @override
  State<VisitPhotos> createState() => _VisitPhotosState();
}

class _VisitPhotosState extends State<VisitPhotos> with LoadsData {
  final _dao = PhotoDao();
  List<Photo> _photos = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async => _photos = await _dao.getForVisit(widget.visit.id!);

  /// Whether the customer agrees, asking when they weren't asked before.
  Future<bool> _hasConsent() async {
    final visit = widget.visit;
    if (await _dao.getConsent(visit.customerId) != null) return true;
    if (!mounted) return false;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Ask the Customer First')),
        content: Text(
          tr('Does {customer} agree that photos of them are kept?\n\n'
          'They stay in this app on this phone, and in the backups you make. You can delete them '
          'at any time.', {'customer': visit.customerName ?? tr('the customer')}),
          style: ctx.text.body,
        ),
        scrollable: true,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('No'))),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(tr('They Agree'))),
        ],
      ),
    );
    if (agreed != true) return false;
    await _dao.giveConsent(visit.customerId);
    return true;
  }

  Future<void> _add(PhotoKind kind) async {
    var agreed = false;
    await trySave(context, () async {
      agreed = await _hasConsent();
      if (agreed) {
        await SettingsDao().setSetting(PhotoPicker.waitingFor, '${widget.visit.id}:${kind.name}');
      }
    });
    if (!agreed || !mounted) return;
    final added = await addPhoto(
      context,
      title: tr('{kind} Photo', {'kind': kind.label}),
      keep: (picture) => _dao.addToVisit(widget.visit.id!, kind, picture),
    );
    await SettingsDao().deleteSetting(PhotoPicker.waitingFor);
    if (added && mounted) await loadData(_load);
  }

  @override
  Widget build(BuildContext context) {
    final isCancelled = widget.visit.isCancelled;
    if (!isReady || (isCancelled && _photos.isEmpty)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.m),
      child: AppCard(children: [
        Text(tr('Photos'), style: context.text.heading),
        const SizedBox(height: AppSpace.s),
        BeforeAfter(
          _photos,
          onDeleted: () => loadData(_load),
          onAdd: isCancelled ? null : _add,
        ),
      ]),
    );
  }
}
