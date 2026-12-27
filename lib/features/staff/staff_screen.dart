import 'package:flutter/material.dart';

import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/staff.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bill_math.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';
import '../../shared/widgets/load_and_save.dart';

/// The people who work at the parlour.
class StaffScreen extends StatefulWidget {
  const StaffScreen({super.key});

  @override
  State<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends State<StaffScreen> with LoadsData {
  List<Staff> _staff = const [];

  @override
  void initState() {
    super.initState();
    loadData(_load);
  }

  Future<void> _load() async => _staff = await StaffDao().getAll();

  Future<void> _edit([Staff? staff]) async {
    final saved =
        await showDialog<bool>(context: context, builder: (_) => _StaffDialog(staff));
    if (saved == true && mounted) await loadData(_load);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(tr('Staff'))),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _edit,
          icon: const Icon(Icons.add_rounded),
          label: Text(tr('Add Person')),
        ),
        body: whenLoaded(() => _staff.isEmpty
            ? EmptyState(
                title: tr('No Staff Yet'),
                subtitle: tr('Add the people who work with you to record who did each service.'),
                icon: Icons.badge_rounded,
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppSpace.l, AppSpace.l, AppSpace.l, 96),
                children: [
                  AppCard(divided: true, children: [
                    for (final s in _staff)
                      AppRow(
                        leading: InitialsAvatar(s.name),
                        title: s.name,
                        subtitle: [
                          if ((s.phone ?? '').isNotEmpty) s.phone!,
                          if (s.commission > 0) tr('{commissionLabel} commission',
                              {'commissionLabel': s.commissionLabel}),
                          if (!s.isActive) tr('No longer works here'),
                        ].join('\n'),
                        onTap: () => _edit(s),
                      ),
                  ]),
                ],
              )),
      );
}

class _StaffDialog extends StatefulWidget {
  final Staff? old;
  const _StaffDialog(this.old);

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _formKey = GlobalKey<FormState>();
  late var _name = widget.old?.name ?? '';
  late var _phone = widget.old?.phone ?? '';
  late var _commission =
      (widget.old?.commission ?? 0) == 0 ? '' : widget.old!.commissionLabel.replaceAll('%', '');
  late var _isActive = widget.old?.isActive ?? true;

  Future<bool> _save() async {
    if (!_formKey.currentState!.validate()) return false;
    await StaffDao().save(Staff(
      id: widget.old?.id,
      name: _name.trim(),
      phone: _phone.trim().isEmpty ? null : _phone.trim(),
      commission: double.tryParse(_commission) ?? 0,
      isActive: _isActive,
      createdDate: widget.old?.createdDate ?? DateTime.now().toIso8601String(),
    ));
    return true;
  }

  Future<void> _delete() async {
    final confirmed = await ConfirmDialog.show(
      context,
      title: tr('Delete {old}?', {'old': widget.old!.name}),
      message: tr('Only for someone added by mistake.'),
      confirmLabel: tr('Delete'),
      confirmColor: context.colors.error,
    );
    if (!confirmed || !mounted) return;
    if (await trySave(context, () => StaffDao().delete(widget.old!.id!)) && mounted) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.old == null ? tr('Add Person') : tr('Edit Person')),
        scrollable: true,
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                initialValue: _name,
                autofocus: widget.old == null,
                textCapitalization: TextCapitalization.words,
                maxLength: 40,
                decoration: InputDecoration(labelText: tr('Name *'), counterText: ''),
                validator: (v) => v!.trim().isEmpty ? tr('Enter the name') : null,
                onChanged: (v) => _name = v,
              ),
              const SizedBox(height: AppSpace.m),
              TextFormField(
                initialValue: _phone,
                keyboardType: TextInputType.phone,
                maxLength: 20,
                decoration: InputDecoration(labelText: tr('Phone (Optional)'), counterText: ''),
                onChanged: (v) => _phone = v,
              ),
              const SizedBox(height: AppSpace.m),
              TextFormField(
                initialValue: _commission,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [percentInputFormatter],
                decoration: InputDecoration(
                  labelText: tr('Commission (Optional)'),
                  suffixText: '%',
                  helperText: tr('Their share of the services they do. A change counts from the next bill.'),
                  helperMaxLines: 3,
                ),
                onChanged: (v) => _commission = v,
              ),
              if (widget.old != null) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Works Here')),
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _delete,
                    style: TextButton.styleFrom(foregroundColor: context.colors.error),
                    child: Text(tr('Delete')),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('Back'))),
          DialogSaveButton(label: tr('Save'), result: true, onSave: _save),
        ],
      );
}
