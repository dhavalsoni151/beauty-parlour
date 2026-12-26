import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/theme/app_theme.dart';
import '../../core/database/database.dart';
import '../../core/providers/customer_provider.dart';
import '../../core/providers/category_provider.dart';
import '../../core/providers/service_provider.dart';
import '../../core/providers/visit_provider.dart';
import '../../core/providers/appointment_provider.dart';
import '../../core/providers/expense_provider.dart';
import '../../core/providers/dashboard_provider.dart';
import '../../core/providers/package_provider.dart';
import '../../core/providers/reminder_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/services/safety_backup_service.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/app_widgets.dart';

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
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Backup & Restore')),
      // Kept outside the list so the result is visible however far it scrolls.
      bottomNavigationBar: _buildStatus(),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Info banner
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.infoLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.info.withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_rounded, color: AppColors.info, size: 20),
                SizedBox(width: 10),
                Expanded(child: Text(
                  'Backup saves all your data as a JSON file. Store it safely in Google Drive or send it to yourself.',
                  style: TextStyle(fontSize: 13, color: AppColors.info),
                )),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Backup section
          const Text('BACKUP', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.5)),
          const SizedBox(height: 10),
          _buildCard([
            _buildActionTile(
              Icons.cloud_upload_rounded,
              'Create Backup',
              'Export all data as a JSON file',
              AppColors.info,
              _createBackup,
            ),
          ]),
          const SizedBox(height: 8),
          Consumer<SettingsProvider>(
            builder: (context, settings, _) {
              final last = settings.lastBackupAt;
              return Text(
                last == null
                    ? 'No backup made yet'
                    : 'Last backup: ${AppFormatters.formatDateTime(last)}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              );
            },
          ),
          const SizedBox(height: 20),

          // Restore section
          const Text('RESTORE', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary, letterSpacing: 0.5)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.errorLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withOpacity(0.3)),
            ),
            child: const Row(
              children: [
                Icon(Icons.warning_rounded, color: AppColors.error, size: 20),
                SizedBox(width: 10),
                Expanded(child: Text(
                  'Restoring replaces ALL existing data. A copy of your current data is kept on this phone first, so you can undo it.',
                  style: TextStyle(fontSize: 13, color: AppColors.error),
                )),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _buildCard([
            _buildActionTile(
              Icons.cloud_download_rounded,
              'Restore from Backup',
              'Select a backup file to restore',
              AppColors.error,
              _restoreBackup,
            ),
          ]),
          if (_safetyCopy != null) ...[
            const SizedBox(height: 10),
            _buildCard([
              _buildActionTile(
                Icons.undo_rounded,
                'Undo Last Restore',
                'Bring back the data you had before it',
                AppColors.warning,
                _undoRestore,
              ),
            ]),
          ],
        ],
      ),
    );
  }

  Widget? _buildStatus() {
    if (!_isLoading && _statusMessage.isEmpty) return null;
    final color = _isError ? AppColors.error : AppColors.success;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _isLoading
            ? const Center(heightFactor: 1, child: CircularProgressIndicator())
            : Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isError ? AppColors.errorLight : AppColors.successLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isError ? Icons.error_rounded : Icons.check_circle_rounded,
                      color: color,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_statusMessage,
                          style: TextStyle(fontSize: 13, color: color)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildActionTile(IconData icon, String title, String subtitle, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: _isLoading ? null : onTap,
      child: Row(
        children: [
          Container(
            width: 44, height: 44,
            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: _isLoading ? AppColors.textHint : color),
        ],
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
      final fileName = 'beauty_parlour_backup_${now.year}${now.month.toString().padLeft(2,'0')}${now.day.toString().padLeft(2,'0')}_${now.hour.toString().padLeft(2,'0')}${now.minute.toString().padLeft(2,'0')}.json';

      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(json);

      // Share file
      final result = await Share.shareXFiles([XFile(file.path)], subject: 'Beauty Parlour Backup', text: 'Backup created on ${now.day}/${now.month}/${now.year}');
      if (result.status == ShareResultStatus.dismissed) {
        _setStatus('Backup not saved. Choose where to send it, such as Google Drive or WhatsApp.', isError: true);
        return;
      }

      await settings.recordBackup(now);
      _setStatus('Backup created: $fileName');
    } catch (e) {
      _setStatus('Could not create the backup: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _restoreBackup() async {
    setState(() { _isLoading = true; _statusMessage = ''; });
    try {
      final result = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.path == null) {
        _setStatus('Restore cancelled. No file was selected.');
        return;
      }
      await _restoreFile(File(result.path!));
    } catch (e) {
      _setStatus('Could not open the file: $e', isError: true);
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
        decoded = jsonDecode(await file.readAsString());
      } on FormatException {
        throw const BackupException('This file is not a Beauty Parlour backup.');
      }
      final summary = BackupService.validate(decoded);
      if (!mounted || !await _confirmRestore(summary, isUndo: isUndo)) return;

      try {
        await _safetyBackups.save();
      } catch (e) {
        debugPrint('Safety copy failed: $e');
        throw const BackupException(
            'Could not save a copy of your current data. Check that the phone '
            'has free storage, then try again.');
      }
      report = await BackupService().importData(
        decoded as Map<String, dynamic>,
        fromSafetyCopy: isUndo,
      );
    } on BackupException catch (e) {
      _setStatus('${e.message} Your data has not been changed.', isError: true);
      return;
    } catch (e) {
      debugPrint('Restore failed: $e');
      _setStatus(
          'This backup could not be restored. Your data has not been changed.',
          isError: true);
      return;
    }

    // The data is restored from here on, so later problems must not be
    // reported as a failed restore.
    try {
      await refresh();
    } catch (e) {
      debugPrint('Refresh after restore failed: $e');
      _setStatus('Data restored. Please close and reopen the app to see it.');
      return;
    }
    await _loadSafetyCopy();
    if (!mounted) return;
    await _showReport(report);
    _setStatus(report.financialMatches
        ? (isUndo ? 'Your previous data is back.' : 'Backup restored successfully!')
        : 'Restored, but financial totals did not reconcile. Please review the report.');
  }

  Future<bool> _confirmRestore(BackupSummary summary, {required bool isUndo}) {
    final date = summary.exportedAt == null
        ? 'an unknown date'
        : AppFormatters.formatDateTime(summary.exportedAt!);
    return ConfirmDialog.show(
      context,
      title: isUndo ? 'Undo Last Restore' : 'Restore Backup',
      message: 'This data is from $date and has ${summary.customers} customers '
          'and ${summary.visits} visits.\n\nIt will REPLACE everything in the '
          'app now. Are you sure?',
      confirmLabel: isUndo ? 'Undo Restore' : 'Restore',
      confirmColor: AppColors.error,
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
        ]);
  }

  Future<void> _showReport(MigrationReport report) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore Report'),
        content: SingleChildScrollView(
          child: Text(report.buildSummary(),
              style: const TextStyle(fontSize: 12, height: 1.4)),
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
