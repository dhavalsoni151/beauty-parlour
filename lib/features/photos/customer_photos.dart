import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/photo.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';
import 'before_after.dart';

/// The before and after photos of a customer's visits, latest first. Shows
/// nothing for a customer who was never asked.
class CustomerPhotos extends StatefulWidget {
  final int customerId;
  final String name;
  const CustomerPhotos({super.key, required this.customerId, required this.name});

  @override
  State<CustomerPhotos> createState() => _CustomerPhotosState();
}

class _CustomerPhotosState extends State<CustomerPhotos> with LoadsData {
  static const _firstVisits = 2;

  final _dao = PhotoDao();
  DateTime? _consent;
  Map<int, List<Photo>> _byVisit = const {};
  bool _showAll = false;

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async {
    _consent = await _dao.getConsent(widget.customerId);
    final byVisit = <int, List<Photo>>{};
    for (final photo in await _dao.getForCustomer(widget.customerId)) {
      (byVisit[photo.visitId!] ??= []).add(photo);
    }
    _byVisit = byVisit;
  }

  Future<void> _deleteAll() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete All Photos?'),
      message: tr('Every photo of {widget} is deleted for good, and the app asks again before '
          'a new one. Backups made earlier still have them.', {'widget': widget.name}),
      confirmLabel: tr('Delete All'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    await saveAndReload(
        () => _dao.withdrawConsent(widget.customerId), tr('Photos deleted'), _load);
  }

  @override
  Widget build(BuildContext context) {
    final consent = _consent;
    if (!isReady || (consent == null && _byVisit.isEmpty)) return const SizedBox.shrink();
    final shown = _byVisit.values.take(_showAll ? _byVisit.length : _firstVisits);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.xl),
        SectionHeader(title: tr('Photos')),
        const SizedBox(height: AppSpace.s),
        for (final photos in shown) ...[
          AppCard(children: [
            Text(AppFormatters.formatDate(DateTime.parse(photos.first.visitDate!)),
                style: context.text.row),
            const SizedBox(height: AppSpace.s),
            BeforeAfter(photos, onDeleted: () => loadData(_load)),
          ]),
          const SizedBox(height: AppSpace.s),
        ],
        if (shown.length < _byVisit.length)
          TextButton(
            onPressed: () => setState(() => _showAll = true),
            child: Text(tr('Show Photos of All {byVisit} Visits', {'byVisit': _byVisit.length})),
          ),
        Text(
          '${consent == null ? tr('Has not agreed to photos.') : tr('Agreed to photos on {consent}.',
              {'consent': AppFormatters.formatDate(consent)})}'
          '${_byVisit.isEmpty ? ' ${tr('Add them on a bill.')}' : ''}',
          style: context.text.label,
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _deleteAll,
            child: Text(_byVisit.isEmpty ? tr('No Longer Agrees') : tr('Delete All Photos')),
          ),
        ),
      ],
    );
  }
}
