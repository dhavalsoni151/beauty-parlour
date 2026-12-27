import 'package:sqflite/sqflite.dart';

import '../../l10n/l10n.dart';

/// True when a row in any of [tables] has [column] set to [id].
Future<bool> isLinked(
    DatabaseExecutor db, String column, int id, List<String> tables) async {
  for (final table in tables) {
    final rows = await db.query(table,
        columns: ['id'], where: '$column = ?', whereArgs: [id], limit: 1);
    if (rows.isNotEmpty) return true;
  }
  return false;
}

/// An error whose [message] is written for the user.
abstract interface class UserMessageException implements Exception {
  String get message;
}

/// Thrown by DAOs when a uniqueness constraint would be violated, so the UI can
/// show a friendly validation message instead of a raw SQLite error.
class DuplicateException implements UserMessageException {
  @override
  final String message;
  const DuplicateException(this.message);
  @override
  String toString() => message;
}

/// Thrown by DAOs when a delete would orphan dependent rows (e.g. deleting a
/// category that still has service types/services, or a customer that still
/// has visits), so the UI can show a friendly validation message instead of a
/// raw SQLite foreign-key error.
class InUseException implements UserMessageException {
  @override
  final String message;
  const InUseException(this.message);
  @override
  String toString() => message;
}

/// Thrown when a customer would be recorded as referred by themselves.
class SelfReferralException implements UserMessageException {
  @override
  String get message => tr('A customer cannot be referred by themselves.');
  @override
  String toString() => message;
}

/// Thrown when the due date of a recurring expense was already dealt with.
class RecurringExpenseException implements UserMessageException {
  const RecurringExpenseException();
  @override
  String get message => tr('This expense was already added, skipped or changed.');
  @override
  String toString() => message;
}

/// Thrown when a change to a bill would break its totals. [message] is safe to
/// show to the user.
class BillException implements UserMessageException {
  @override
  final String message;
  const BillException(this.message);
  @override
  String toString() => message;
}

/// Thrown when a file of customers or services can't be imported.
class ImportException implements UserMessageException {
  @override
  final String message;
  const ImportException(this.message);
  @override
  String toString() => message;
}

/// Thrown when a backup file cannot be restored. [message] is safe to show to
/// the user.
class BackupException implements UserMessageException {
  @override
  final String message;
  const BackupException(this.message);
  @override
  String toString() => message;
}
