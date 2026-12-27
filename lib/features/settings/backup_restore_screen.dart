import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/services/backup_files.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/reminder_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/safety_backup_service.dart';
import '../../core/utils/formatters.dart';
import '../visits/unfinished_bill.dart';
import '../../shared/widgets/app_widgets.dart';
import '../../shared/widgets/design.dart';

class BackupRestoreScreen extends StatefulWidget {
  /// Replaceable in tests; the app uses the default.
  final SafetyBackupService? safetyBackups;

  const BackupRestoreScreen({super.key, this.safetyBackups});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  bool _isLoading = false;
  String _statusMessage = '';
  bool _isError = false;

  late final _safetyBackups = widget.safetyBackups ?? SafetyBackupService();
  File? _safetyCopy;

  @override
  void initState() {
    super.initState();
    _loadSafetyCopy();
  }

  Future<void> _loadSafetyCopy() async {
    try {
      final file = await _safetyBackups.latest();
      if (mounted) setState(() => _safetyCopy = file);
    } catch (e) {
      debugPrint('Could not look for a safety copy: $e');
    }
  }

  void _setStatus(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusMessage = message;
      _isError = isError;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(title: Text(tr('Backup & Restore'))),
      // Kept outside the list so the result is visible however far it scrolls.
      bottomNavigationBar: _buildStatus(),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SectionHeader(title: tr('Back Up')),
          const SizedBox(height: AppSpace.s),
          Consumer<SettingsProvider>(
            builder: (context, settings, _) {
              final last = settings.lastBackupAt;
              return AppCard(children: [
                Text(
                  last == null
                      ? tr('No backup made yet')
                      : tr('Last backup: {value}', {'value': AppFormatters.formatDateTime(last)}),
                  style: context.text.row,
                ),
                const SizedBox(height: AppSpace.xs),
                Text(
                  tr('A backup is one file with all your data and photos. Keep it away from this phone, such as '
                  'in Google Drive, so nothing is lost if the phone is.'),
                  style: context.text.body,
                ),
                const SizedBox(height: AppSpace.m),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _createBackup,
                  icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                  label: Text(tr('Create Backup')),
                ),
              ]);
            },
          ),
          const SizedBox(height: AppSpace.xl),
          SectionHeader(title: tr('Restore')),
          const SizedBox(height: AppSpace.s),
          AppCard(padding: EdgeInsets.zero, children: [
            Notice(
              tr('Restoring replaces ALL the data in the app now with the data in the file.'),
              tone: NoticeTone.problem,
              rounded: false,
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.l),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('A copy of your current data is kept on this phone first, so you can undo it.'),
                    style: context.text.body,
                  ),
                  const SizedBox(height: AppSpace.m),
                  OutlinedButton.icon(
                    onPressed: _isLoading ? null : _restoreBackup,
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: Text(tr('Restore from a Backup')),
                  ),
                  if (_safetyCopy != null) ...[
                    const SizedBox(height: AppSpace.s),
                    TextButton.icon(
                      onPressed: _isLoading ? null : _undoRestore,
                      icon: const Icon(Icons.undo_rounded, size: 18),
                      label: Text(tr('Undo Last Restore')),
                    ),
                  ],
                ],
              ),
            ),
          ]),
        ],
      ),
    );
  }

  Widget? _buildStatus() {
    if (!_isLoading && _statusMessage.isEmpty) return null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _isLoading
            ? const Center(heightFactor: 1, child: CircularProgressIndicator())
            : Notice(_statusMessage, tone: _isError ? NoticeTone.problem : NoticeTone.success),
      ),
    );
  }

  Future<void> _createBackup() async {
    final settings = context.read<SettingsProvider>();
    setState(() { _isLoading = true; _statusMessage = ''; });
    try {
      final data = await BackupService().exportAllData();
      final json = const JsonEncoder.withIndent('  ').convert(data);
      final now = DateTime.now();
      final file = await BackupFiles().write(now, json, photos: await PhotoDao().getFiles());
      final fileName = file.uri.pathSegments.last;

      // Share file
      final result = await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        subject: tr('{parlourName} Backup', {'parlourName': settings.parlourName}),
        text: tr('Backup created on {day}/{month}/{year}',
            {'day': now.day, 'month': now.month, 'year': now.year}),
      ));
      if (result.status == ShareResultStatus.dismissed) {
        _setStatus(tr('Backup not saved. Choose where to send it, such as Google Drive or WhatsApp.'), isError: true);
        return;
      }

      await settings.recordBackup(now);
      _setStatus(tr('Backup created: {fileName}', {'fileName': fileName}));
    } catch (e) {
      debugPrint('Backup failed: $e');
      _setStatus(tr('The backup could not be created. Please try again.'), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreBackup() async {
    setState(() { _isLoading = true; _statusMessage = ''; });
    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: BackupFiles.extensions,
      );
      if (result == null || result.path == null) {
        _setStatus(tr('Restore cancelled. No file was selected.'));
        return;
      }
      await _restoreFile(File(result.path!));
    } catch (e) {
      debugPrint('Opening a backup failed: $e');
      _setStatus(tr('The file could not be opened. Your data has not been changed.'), isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _undoRestore() async {
    final copy = _safetyCopy;
    if (copy == null) return;
    setState(() { _isLoading = true; _statusMessage = ''; });
    try {
      await _restoreFile(copy, isUndo: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Checks the file, asks for confirmation, keeps a copy of the current data
  /// and only then replaces it.
  Future<void> _restoreFile(File file, {bool isUndo = false}) async {
    final MigrationReport report;
    final Future<void> Function() refresh = _refreshAppState();
    try {
      final Object? decoded;
      try {
        decoded = jsonDecode(await BackupFiles.readData(file));
      } on FormatException {
        throw BackupException(tr('This file is not a Beauty Parlour backup.'));
      }
      final summary = BackupService.validate(decoded);
      if (!mounted || !await _confirmRestore(summary, isUndo: isUndo)) return;

      try {
        await _safetyBackups.save();
      } catch (e) {
        debugPrint('Safety copy failed: $e');
        throw BackupException(
            tr('Could not save a copy of your current data. Check that the phone '
            'has free storage, then try again.'));
      }
      // Before the data, so that it never names pictures that aren't there.
      await BackupFiles.restorePhotos(file);
      report = await BackupService().importData(
        decoded as Map<String, dynamic>,
        fromSafetyCopy: isUndo,
      );
    } on BackupException catch (e) {
      _setStatus(tr('{message} Your data has not been changed.',
          {'message': e.message}), isError: true);
      return;
    } catch (e) {
      debugPrint('Restore failed: $e');
      _setStatus(
          tr('This backup could not be restored. Your data has not been changed.'),
          isError: true);
      return;
    }

    // The data is restored from here on, so later problems must not be
    // reported as a failed restore.
    try {
      await refresh();
    } catch (e) {
      debugPrint('Refresh after restore failed: $e');
      _setStatus(tr('Data restored. Please close and reopen the app to see it.'));
      return;
    }
    await _loadSafetyCopy();
    if (!mounted) return;
    await _showReport(report);
    _setStatus(report.financialMatches
        ? (isUndo ? tr('Your previous data is back.') : tr('Backup restored'))
        : tr('Restored, but financial totals did not reconcile. Please review the report.'));
  }

  Future<bool> _confirmRestore(BackupSummary summary, {required bool isUndo}) {
    final date = summary.exportedAt == null
        ? tr('an unknown date')
        : AppFormatters.formatDateTime(summary.exportedAt!);
    return ConfirmDialog.show(
      context,
      title: isUndo ? tr('Undo Last Restore') : tr('Replace All Data?'),
      message: tr('This data is from {date} and has {customers} customers '
          'and {visits} visits.\n\nIt will REPLACE everything in the '
          'app now. Are you sure?', {'date': date, 'customers': summary.customers, 'visits': summary.visits}),
      confirmLabel: isUndo ? tr('Undo Restore') : tr('Replace All'),
      confirmColor: context.colors.error,
    );
  }

  /// Returns a function that re-fetches every provider's cached data after a
  /// restore. The providers are looked up now so that the refresh still runs if
  /// the user leaves this screen while the restore is in progress.
  Future<void> Function() _refreshAppState() {
    final settings = context.read<SettingsProvider>();
    final customers = context.read<CustomerProvider>();
    final categories = context.read<CategoryProvider>();
    final services = context.read<ServiceProvider>();
    final visits = context.read<VisitProvider>();
    final appointments = context.read<AppointmentProvider>();
    final expenses = context.read<ExpenseProvider>();
    final packages = context.read<PackageProvider>();
    final reminders = context.read<ReminderProvider>();
    final dashboard = context.read<DashboardProvider>();
    return () => Future.wait([
          settings.loadSettings(),
          customers.loadCustomers(),
          categories.loadCategories(),
          services.loadServices(),
          visits.loadVisits(),
          visits.loadPendingVisits(),
          appointments.loadAppointments(),
          appointments.loadUpcomingAppointments(),
          appointments.rescheduleAllReminders(),
          expenses.loadExpenses(),
          packages.loadPackages(),
          reminders.loadSettings(),
          dashboard.loadDashboard(),
          UnfinishedBill.load(),
        ]);
  }

  Future<void> _showReport(MigrationReport report) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('What Was Restored')),
        content: SingleChildScrollView(
          child: Text(report.buildSummary(),
              style: ctx.text.label.copyWith(color: ctx.colors.textPrimary)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}
