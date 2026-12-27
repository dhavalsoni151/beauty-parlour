import 'package:flutter/material.dart';

import '../../core/models/prepaid.dart';
import '../../core/models/visit_models.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import 'bill_dialogs.dart';
import 'design.dart';

/// Everything that added to prepaid money or used it, latest first. An entry
/// made by mistake can be cancelled; a bill opens instead.
class PrepaidHistory extends StatelessWidget {
  final List<PrepaidLine> lines;
  final void Function(int entryId, String reason) onCancel;
  final ValueChanged<int> onOpenBill;
  const PrepaidHistory(this.lines, {super.key, required this.onCancel, required this.onOpenBill});

  Future<void> _cancel(BuildContext context, int entryId) async {
    final reason = await askReason(
      context,
      title: 'Cancel This Entry?',
      message: 'Use this only for a mistake. It stays in the history but no longer counts.',
      confirm: 'Cancel Entry',
    );
    if (reason != null) onCancel(entryId, reason);
  }

  @override
  Widget build(BuildContext context) => AppCard(divided: true, children: [
        for (final line in lines)
          AppRow(
            title: line.label,
            subtitle: [
              AppFormatters.formatDateTime(DateTime.parse(line.date)),
              ?line.method?.label,
              ?line.note,
              if (line.isCancelled) 'Cancelled: ${line.cancelReason}',
            ].join('\n'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(
                '${line.amount < 0 ? '- ' : '+ '}${AppFormatters.formatCurrency(line.amount.abs())}',
                style: context.text.row.copyWith(
                  color: line.isCancelled ? context.colors.textSecondary : null,
                  decoration: line.isCancelled ? TextDecoration.lineThrough : null,
                ),
              ),
              // What a bill added goes with that bill.
              if (line.entryId case final id?
                  when !line.isCancelled && line.visitId == null && line.method != null)
                PopupMenuButton<void>(
                  tooltip: 'Change entry',
                  icon: Icon(Icons.more_vert_rounded, size: 20, color: context.colors.textSecondary),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                        onTap: () => _cancel(context, id), child: const Text('Cancel entry')),
                  ],
                ),
            ]),
            onTap: line.visitId == null ? null : () => onOpenBill(line.visitId!),
          ),
      ]);
}
