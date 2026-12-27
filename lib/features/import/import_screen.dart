import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/l10n.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/services/record_import.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';
import '../../shared/widgets/design.dart';

/// Adds customers or services from an Excel or CSV file, after a preview.
class ImportScreen extends StatefulWidget {
  /// Lets tests supply a file.
  final Future<List<int>?> Function() pickFile;
  const ImportScreen({super.key, this.pickFile = _pickFile});

  static Future<List<int>?> _pickFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['xlsx', 'csv'],
    );
    final path = file?.path;
    if (path == null) return null;
    try {
      return await File(path).readAsBytes();
    } finally {
      // The picker leaves a copy, which holds customers' details.
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (e) {
        debugPrint('Removing the copied file failed: $e');
      }
    }
  }

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  ImportKind _kind = ImportKind.customers;
  ImportPreview? _preview;
  bool _isBusy = false;

  Future<bool> _run(Future<void> Function() work, String failure) async {
    if (_isBusy) return false;
    setState(() => _isBusy = true);
    final worked = await trySave(context, work, failure: failure);
    if (mounted) setState(() => _isBusy = false);
    return worked;
  }

  Future<void> _shareTemplate() => _run(() async {
        await inEnglish(() => SharePlus.instance.share(ShareParams(
          files: [
            XFile.fromData(Uint8List.fromList(buildImportTemplate(_kind)),
                mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
          ],
          fileNameOverrides: ['${_kind.label}-Template.xlsx'],
          subject: '${_kind.label} template',
        )));
      }, tr('The template could not be shared. Please try again.'));

  Future<void> _choose() => _run(() async {
        final bytes = await widget.pickFile();
        if (bytes == null) return;
        if (mounted) setState(() => _preview = null);
        final preview = await previewImport(_kind, bytes);
        if (mounted) setState(() => _preview = preview);
      }, tr('The file could not be opened. Please try again.'));

  Future<void> _save() async {
    final preview = _preview!;
    final customers = context.read<CustomerProvider>();
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!await _run(preview.save, tr('Nothing was added. Please try again.'))) return;
    messenger.say(tr('Added {count}', {'count': _count(preview.newCount)}));
    if (mounted) navigator.pop();
    await (preview.kind == ImportKind.customers
        ? customers.loadCustomers()
        : Future.wait([categories.loadCategories(), services.loadServices()]));
  }

  String _count(int count) => switch ((_kind, count)) {
        (ImportKind.customers, 1) => tr('1 customer'),
        (ImportKind.customers, _) => tr('{count} customers', {'count': count}),
        (ImportKind.services, 1) => tr('1 service'),
        (ImportKind.services, _) => tr('{count} services', {'count': count}),
      };

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(tr('Import From a File')),
        bottom: _isBusy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
            : null,
      ),
      bottomNavigationBar: preview == null || !preview.canSave
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: _isBusy ? null : _save,
                  child: Text(tr('Add {count}', {'count': _count(preview.newCount)})),
                ),
              ),
            ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(children: _steps()),
          ),
          if (preview != null) ..._results(preview),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
      ),
    );
  }

  List<Widget> _steps() => [
        SegmentedButton<ImportKind>(
          direction: context.hasLargeText ? Axis.vertical : Axis.horizontal,
          segments: [
            for (final kind in ImportKind.values)
              ButtonSegment(value: kind, label: Text(kind.label)),
          ],
          selected: {_kind},
          onSelectionChanged: _isBusy
              ? null
              : (chosen) => setState(() {
                    _kind = chosen.single;
                    _preview = null;
                  }),
        ),
        const SizedBox(height: 16),
        Text(
          tr('Get the template and fill it in on a computer or phone. Then choose the file here. '
          'You see what will be added before anything is saved.'),
          style: context.text.body,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : _shareTemplate,
          icon: const Icon(Icons.table_view_rounded),
          label: Text(tr('Get the Template')),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _isBusy ? null : _choose,
          icon: const Icon(Icons.folder_open_rounded),
          label: Text(_preview == null ? tr('Choose a File') : tr('Choose Another File')),
        ),
      ];

  List<Widget> _results(ImportPreview preview) => [
        if (preview.errors.isNotEmpty)
          ..._section(
            tr('To Correct: {errors}', {'errors': preview.errors.length}),
            tr('Nothing can be added until these rows are corrected in the file. '
                'Then choose the file again.'),
            context.colors.error,
            preview.errors.length,
            (i) => _skipped(preview.errors[i]),
          ),
        if (preview.duplicates.isNotEmpty)
          ..._section(
            tr('Left Out: {duplicates}', {'duplicates': preview.duplicates.length}),
            tr('These are already in the app, or twice in the file.'),
            context.colors.warning,
            preview.duplicates.length,
            (i) => _skipped(preview.duplicates[i]),
          ),
        ..._section(
          tr('New: {newCount}', {'newCount': preview.newCount}),
          preview.newCount == 0 ? tr('There is nothing new in this file.') : null,
          context.colors.success,
          preview.newCount,
          (i) => switch (preview.kind) {
            ImportKind.customers => () {
                final c = preview.customers[i];
                return (
                  c.name,
                  [
                    c.phone ?? tr('No phone number'),
                    if (c.birthDate case final date?) tr('Birthday {dateTime}',
                        {'dateTime': AppFormatters.formatDate(DateTime.parse(date))}),
                  ].join(' · '),
                );
              }(),
            ImportKind.services => () {
                final s = preview.services[i];
                return (
                  s.name,
                  [
                    s.category,
                    ?s.type,
                    AppFormatters.formatCurrency(s.price),
                    if (s.minutes case final minutes?) tr('{minutes} min', {'minutes': minutes}),
                  ].join(' · '),
                );
              }(),
          },
        ),
      ];

  (String, String) _skipped(SkippedRow row) => (
        row.name.isEmpty ? tr('Row {row}', {'row': row.row}) : tr('Row {row}: {row2}',
            {'row': row.row, 'row2': row.name}),
        row.reason,
      );

  List<Widget> _section(String title, String? text, Color color, int count,
          (String, String) Function(int) item) =>
      [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: context.text.heading.copyWith(color: color)),
                if (text != null)
                  Text(text, style: context.text.body),
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: count,
          itemBuilder: (context, i) {
            final (title, subtitle) = item(i);
            return ListTile(dense: true, title: Text(title), subtitle: Text(subtitle));
          },
        ),
      ];
}
