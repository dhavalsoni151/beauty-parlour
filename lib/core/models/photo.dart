import 'dart:io';

import '../l10n/l10n.dart';

/// What a photo shows.
enum PhotoKind {
  before('Before'),
  after('After'),
  bill('Bill');

  const PhotoKind(this._label);
  final String _label;
  String get label => tr(_label);
}

/// A photo of a visit's result or of an expense's bill. The picture itself is
/// [file], in the app's private folder.
class Photo {
  /// Null until it is saved with its expense.
  final int? id;
  final String fileName;
  final File file;
  final PhotoKind kind;
  final int? visitId;
  final int? expenseId;

  /// Joined from the visit; null for the photo of an expense.
  final String? visitDate;

  /// A bill just photographed, for an expense that isn't saved yet.
  Photo.unsavedBill(this.file)
      : id = null,
        fileName = file.uri.pathSegments.last,
        kind = PhotoKind.bill,
        visitId = null,
        expenseId = null,
        visitDate = null;

  Photo.fromMap(Map<String, Object?> map, Directory folder)
      : id = map['id'] as int,
        fileName = map['file_name'] as String,
        file = File('${folder.path}/${map['file_name']}'),
        kind = PhotoKind.values.firstWhere((k) => k.name == map['kind'],
            orElse: () => PhotoKind.after),
        visitId = map['visit_id'] as int?,
        expenseId = map['expense_id'] as int?,
        visitDate = map['visit_date'] as String?;
}
