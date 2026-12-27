import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/models/app_feature.dart';
import '../../core/models/staff.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/design.dart';

typedef StaffedService = ({String name, int? staffId});

/// A row that shows who does each of [services], and changes it. There is none
/// for a parlour without staff. [onChanged] gets the position of the service.
List<Widget> staffRow(
  BuildContext context, {
  required List<Staff> staff,
  required List<StaffedService> services,
  required void Function(int index, int? staffId) onChanged,
  bool isEnabled = true,
}) {
  final chosen = {for (final s in services) s.staffId};
  final offered = [for (final s in staff) if (s.isActive || chosen.contains(s.id)) s];
  final isShown = context.shows(AppFeature.staff) || chosen.any((id) => id != null);
  if (offered.isEmpty || !isShown) return const [];
  final names = [for (final s in offered) if (chosen.contains(s.id)) s.name];
  return [
    AppRow(
      title: tr('Staff'),
      subtitle: names.isEmpty ? tr('Who does the work') : names.join(', '),
      trailing: names.isEmpty ? Text(tr('Choose'), style: context.text.row) : null,
      onTap: !isEnabled
          ? null
          : () => showAppSheet<void>(
                context,
                title: tr('Who Does the Work'),
                builder: (_) => _StaffChoice(offered, services, onChanged),
              ),
    ),
  ];
}

class _StaffChoice extends StatefulWidget {
  final List<Staff> staff;
  final List<StaffedService> services;
  final void Function(int index, int? staffId) onChanged;
  const _StaffChoice(this.staff, this.services, this.onChanged);

  @override
  State<_StaffChoice> createState() => _StaffChoiceState();
}

class _StaffChoiceState extends State<_StaffChoice> {
  late final _chosen = [for (final s in widget.services) s.staffId];

  void _choose(int index, int? id) {
    _chosen[index] = id;
    widget.onChanged(index, id);
  }

  Widget _people(int? chosen, ValueChanged<int?> onChosen) => Wrap(
        spacing: AppSpace.s,
        children: [
          for (final s in widget.staff)
            ChoiceChip(
              label: Text(s.name),
              selected: s.id == chosen,
              // Tapping the one chosen takes them off again.
              onSelected: (on) => setState(() => onChosen(on ? s.id : null)),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final everyone = _chosen.toSet();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_chosen.length > 1) ...[
          Text(tr('All services'), style: context.text.heading),
          _people(everyone.length == 1 ? everyone.single : null, (id) {
            for (var i = 0; i < _chosen.length; i++) {
              _choose(i, id);
            }
          }),
          const Divider(height: AppSpace.xl),
        ],
        for (final (i, s) in widget.services.indexed) ...[
          Text(s.name, style: context.text.row),
          _people(_chosen[i], (id) => _choose(i, id)),
          const SizedBox(height: AppSpace.m),
        ],
        ElevatedButton(onPressed: () => Navigator.pop(context), child: Text(tr('Done'))),
      ],
    );
  }
}
