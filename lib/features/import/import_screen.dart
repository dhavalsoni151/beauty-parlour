import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers/category_provider.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/services/record_import.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/load_and_save.dart';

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
        await SharePlus.instance.share(ShareParams(
          files: [
            XFile.fromData(Uint8List.fromList(buildImportTemplate(_kind)),
                mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')
          ],
          fileNameOverrides: ['${_kind.label}-Template.xlsx'],
          subject: '${_kind.label} template',
        ));
      }, 'The template could not be shared. Please try again.');

  Future<void> _choose() => _run(() async {
        final bytes = await widget.pickFile();
        if (bytes == null) return;
        if (mounted) setState(() => _preview = null);
        final preview = await previewImport(_kind, bytes);
        if (mounted) setState(() => _preview = preview);
      }, 'The file could not be opened. Please try again.');

  Future<void> _save() async {
    final preview = _preview!;
    final customers = context.read<CustomerProvider>();
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    if (!await _run(preview.save, 'Nothing was added. Please try again.')) return;
    messenger.showSnackBar(SnackBar(content: Text('Added ${_count(preview.newCount)}')));
    if (mounted) navigator.pop();
    await (preview.kind == ImportKind.customers
        ? customers.loadCustomers()
        : Future.wait([categories.loadCategories(), services.loadServices()]));
  }

  String _count(int count) {
    final word = _kind == ImportKind.customers ? 'customer' : 'service';
    return '$count $word${count == 1 ? '' : 's'}';
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Import From a File'),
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
                  child: Text('Add ${_count(preview.newCount)}'),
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
        const Text(
          'Get the template and fill it in on a computer or phone. Then choose the file here. '
          'You see what will be added before anything is saved.',
          style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _isBusy ? null : _shareTemplate,
          icon: const Icon(Icons.table_view_rounded),
          label: const Text('Get the Template'),
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _isBusy ? null : _choose,
          icon: const Icon(Icons.folder_open_rounded),
          label: Text(_preview == null ? 'Choose a File' : 'Choose Another File'),
        ),
      ];

  List<Widget> _results(ImportPreview preview) => [
        if (preview.errors.isNotEmpty)
          ..._section(
            'To Correct: ${preview.errors.length}',
            'Nothing can be added until these rows are corrected in the file. '
                'Then choose the file again.',
            AppColors.error,
            preview.errors.length,
            (i) => _skipped(preview.errors[i]),
          ),
        if (preview.duplicates.isNotEmpty)
          ..._section(
            'Left Out: ${preview.duplicates.length}',
            'These are already in the app, or twice in the file.',
            AppColors.warning,
            preview.duplicates.length,
            (i) => _skipped(preview.duplicates[i]),
          ),
        ..._section(
          'New: ${preview.newCount}',
          preview.newCount == 0 ? 'There is nothing new in this file.' : null,
          AppColors.success,
          preview.newCount,
          (i) => switch (preview.kind) {
            ImportKind.customers => () {
                final c = preview.customers[i];
                return (
                  c.name,
                  [
                    c.phone ?? 'No phone number',
                    if (c.birthDate case final date?) 'Birthday ${AppFormatters.formatDate(DateTime.parse(date))}',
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
                    if (s.minutes case final minutes?) '$minutes min',
                  ].join(' · '),
                );
              }(),
          },
        ),
      ];

  (String, String) _skipped(SkippedRow row) => (
        row.name.isEmpty ? 'Row ${row.row}' : 'Row ${row.row}: ${row.name}',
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
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color)),
                if (text != null)
                  Text(text, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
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
