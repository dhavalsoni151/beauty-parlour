import 'dart:io';

/// What a photo shows.
enum PhotoKind {
  before('Before'),
  after('After'),
  bill('Bill');

  const PhotoKind(this.label);
  final String label;
}

/// A photo of a visit's result or of an expense's bill. The picture itself is
/// [file], in the app's private folder.
class Photo {
  final int id;
  final String fileName;
  final File file;
  final PhotoKind kind;
  final int? visitId;
  final int? expenseId;

  /// Joined from the visit; null for the photo of an expense.
  final String? visitDate;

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
