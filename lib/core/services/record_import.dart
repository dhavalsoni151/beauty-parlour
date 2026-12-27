import 'dart:convert';

import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart' show compute, debugPrint;
import 'package:sqflite/sqflite.dart' show Transaction;

import '../l10n/l10n.dart';
import '../database/database.dart';
import '../models/customer_models.dart';
import '../utils/formatters.dart';

/// What can be imported, with the columns of its file. [columns] maps each
/// heading to what to write under it.
enum ImportKind {
  customers('Customers', ['Name'], {
    'Name': 'Needed. The customer\'s name.',
    'Phone': 'The phone number, with or without +91.',
    'Birthday': 'Day, month and year, such as 25/12/1990.',
    'Allergies': 'Shown in red when making a bill.',
    'Skin Type': 'Normal, Dry, Oily, Combination or Sensitive.',
    'Hair Colour Formula': 'Any text.',
    'Preferences': 'Any text.',
    'Notes': 'Any text.',
  }),
  services('Services', ['Category', 'Service', 'Price'], {
    'Category': 'Needed. Such as Hair or Wax. A new one is added if you don\'t have it yet.',
    'Service Type': 'A group inside the category, such as Rica Wax.',
    'Service': 'Needed. The name of the service.',
    'Price': 'Needed. A number, such as 500.',
    'Time Taken': 'In minutes, such as 45.',
    'Return After': 'Days until the customer usually needs it again, such as 30.',
  });

  final String _label;
  String get label => tr(_label);
  final List<String> needed;
  final Map<String, String> columns;
  const ImportKind(this._label, this.needed, this.columns);
}

/// Other headings people use for the same column.
const _otherHeadings = {
  'customername': 'name',
  'mobile': 'phone',
  'mobilenumber': 'phone',
  'phonenumber': 'phone',
  'birthdate': 'birthday',
  'dateofbirth': 'birthday',
  'dob': 'birthday',
  'haircolorformula': 'haircolourformula',
  'servicename': 'service',
  'rate': 'price',
  'timetakenminutes': 'timetaken',
  'returnafterdays': 'returnafter',
};

const _maxBytes = 5 * 1024 * 1024;
const _maxRows = 5000;

/// A row of the file that is not added, and why.
typedef SkippedRow = ({int row, String name, String reason});

class ServiceRow {
  final String category;
  final String? type;
  final String name;
  final double price;
  final int? minutes;
  final int? returnAfterDays;
  const ServiceRow(
      this.category, this.type, this.name, this.price, this.minutes, this.returnAfterDays);
}

/// What a file would add. Nothing is saved until [save].
class ImportPreview {
  final ImportKind kind;
  final List<Customer> customers;
  final List<ServiceRow> services;

  /// Rows that are already in the app, or earlier in the file. They are left out.
  final List<SkippedRow> duplicates;

  /// Rows to correct. Nothing can be saved while there are any.
  final List<SkippedRow> errors;

  const ImportPreview(this.kind,
      {this.customers = const [],
      this.services = const [],
      required this.duplicates,
      required this.errors});

  int get newCount => customers.length + services.length;
  bool get canSave => errors.isEmpty && newCount > 0;

  /// Adds every new row, or none if anything goes wrong.
  Future<void> save() async {
    if (!canSave) throw StateError('Nothing to import');
    final db = await AppDatabase.instance.database;
    await db.transaction(saveIn);
  }

  /// [save], as part of a larger change.
  Future<void> saveIn(Transaction txn) async {
    final batch = txn.batch();
    for (final customer in customers) {
      batch.insert('customers', customer.toMap());
    }
    await batch.commit(noResult: true);
    if (services.isNotEmpty) await _saveServices(txn);
  }

  Future<void> _saveServices(Transaction txn) async {
    final now = DateTime.now().toIso8601String();
    Future<int> nextPlace(String table) async =>
        ((await txn.rawQuery('SELECT MAX(display_order) AS last FROM $table')).single['last']
                as int? ??
            0) +
        1;
    var categoryPlace = await nextPlace('categories');
    var typePlace = await nextPlace('service_types');
    var servicePlace = await nextPlace('services');
    final categories = {
      for (final row in await txn.query('categories', where: 'is_active = 1'))
        _key(row['name'] as String): row['id'] as int,
    };
    final types = {
      for (final row in await txn.query('service_types'))
        (row['category_id'] as int, _key(row['name'] as String)): row['id'] as int,
    };
    for (final row in services) {
      final category = categories[_key(row.category)] ??= await txn.insert(
          'categories',
          Category(name: row.category, createdDate: now, displayOrder: categoryPlace++).toMap());
      int? type;
      if (row.type case final name?) {
        type = types[(category, _key(name))] ??= await txn.insert(
            'service_types',
            ServiceType(
                    categoryId: category,
                    name: name,
                    createdDate: now,
                    displayOrder: typePlace++)
                .toMap());
      }
      await txn.insert(
          'services',
          Service(
            categoryId: category,
            serviceTypeId: type,
            name: row.name,
            defaultPrice: row.price,
            createdDate: now,
            displayOrder: servicePlace++,
            durationMinutes: row.minutes,
            returnAfterDays: row.returnAfterDays,
          ).toMap());
    }
  }
}

String _key(String name) => name.trim().toLowerCase();

/// An empty Excel file with the right headings, and a sheet that explains them.
List<int> buildImportTemplate(ImportKind kind) {
  final excel = Excel.createExcel();
  excel.rename(excel.getDefaultSheet()!, kind.label);
  final sheet = excel[kind.label];
  final help = excel['How to Fill In'];
  final bold = CellStyle(bold: true);
  void write(Sheet sheet, int column, int row, String text, [CellStyle? style]) =>
      sheet.updateCell(CellIndex.indexByColumnRow(columnIndex: column, rowIndex: row),
          TextCellValue(text),
          cellStyle: style);
  for (final (i, column) in kind.columns.entries.indexed) {
    write(sheet, i, 0, column.key, bold);
    sheet.setColumnWidth(i, 22);
    write(help, 0, i, column.key, bold);
    write(help, 1, i, column.value);
  }
  help
    ..setColumnWidth(0, 24)
    ..setColumnWidth(1, 70);
  return excel.encode()!;
}

/// Reads [bytes], an Excel or CSV file, and compares it with what is saved.
/// Throws an [ImportException] when the file can't be used at all.
Future<ImportPreview> previewImport(ImportKind kind, List<int> bytes) async {
  if (bytes.length > _maxBytes) {
    throw ImportException(tr('This file is too large. Split it into smaller files.'));
  }
  final List<List<Object?>> table;
  try {
    table = await compute(_readTable, (kind, bytes));
  } catch (e) {
    debugPrint('Reading an import file failed: $e');
    throw ImportException(tr('This file could not be read. Save it as an Excel (.xlsx) or CSV file, then try again.'));
  }
  final head = _findHeadings(kind, table);
  if (head == null) {
    throw ImportException(kind.needed.length == 1
        ? tr('This file has no {column} column. Copy your list into the template, then try again.',
            {'column': kind.needed.single})
        : tr('This file has no {columns} columns. Copy your list into the template, then try again.',
            {'columns': _list(kind.needed)}));
  }
  final rows = <_Row>[
    for (var i = head.row + 1; i < table.length; i++)
      if (table[i].any((cell) => _text(cell) != null)) _Row(i + 1, table[i], head.columns),
  ];
  if (rows.isEmpty) throw ImportException(tr('This file has headings but no rows under them.'));
  if (rows.length > _maxRows) {
    throw ImportException(
        tr('This file has more than {maxRows} rows. Split it into smaller files.',
            {'maxRows': _maxRows}));
  }
  return switch (kind) {
    ImportKind.customers => _previewCustomers(rows),
    ImportKind.services => _previewServices(rows),
  };
}

String _list(List<String> words) => words.length == 1
    ? words.single
    : tr('{words} or {last}',
        {'words': words.sublist(0, words.length - 1).join(', '), 'last': words.last});

String _headingKey(Object? cell) {
  final key = (_text(cell) ?? '').toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  return _otherHeadings[key] ?? key;
}

/// The headings may come after a title, so the first rows are searched.
({int row, Map<String, int> columns})? _findHeadings(ImportKind kind, List<List<Object?>> table) {
  for (final (i, cells) in table.take(20).indexed) {
    final keys = [for (final cell in cells) _headingKey(cell)];
    final columns = {
      for (final name in kind.columns.keys)
        if (keys.contains(_headingKey(name))) name: keys.indexOf(_headingKey(name)),
    };
    if (kind.needed.every(columns.containsKey)) return (row: i, columns: columns);
  }
  return null;
}

/// A cell as text, or null when it is empty.
String? _text(Object? cell) {
  final text = switch (cell) {
    null => '',
    // Excel keeps a phone number as a decimal number.
    double() when cell == cell.roundToDouble() && cell.abs() < 1e15 => cell.toStringAsFixed(0),
    DateTime() => AppFormatters.formatDate(cell),
    _ => '$cell'.trim(),
  };
  return text.isEmpty ? null : text;
}

/// One row of the file, collecting what is wrong with it.
class _Row {
  final int number;
  final List<Object?> _cells;
  final Map<String, int> _columns;
  final problems = <String>[];
  _Row(this.number, this._cells, this._columns);

  Object? _cell(String column) {
    final i = _columns[column];
    return i == null || i >= _cells.length ? null : _cells[i];
  }

  String? text(String column) {
    final value = _text(_cell(column));
    if (value != null && value.startsWith('=')) {
      problems.add(tr('{column} has a formula. Type the value instead.', {'column': column}));
      return null;
    }
    return value;
  }

  String needed(String column) {
    final before = problems.length;
    final value = text(column);
    if (value == null && problems.length == before) {
      problems.add(tr('{column} is missing.',
        {'column': column}));
    }
    return value ?? '';
  }

  String? phone() {
    final value = text('Phone');
    if (value == null) return null;
    final digits = value.replaceAll(RegExp(r'[\s()+.-]'), '');
    if (RegExp(r'^\d{7,15}$').hasMatch(digits)) return value;
    problems.add(tr('The phone number "{value}" is not complete.', {'value': value}));
    return null;
  }

  String? birthday(DateTime today) {
    final cell = _cell('Birthday');
    final value = text('Birthday');
    if (value == null) return null;
    final date = cell is DateTime ? cell : _parseDate(value);
    if (date == null) {
      problems.add(tr('The birthday "{value}" is not a date. Write it like 25/12/1990.',
          {'value': value}));
    } else if (date.year < 1900 || date.isAfter(today)) {
      problems.add(tr('The birthday "{value}" can\'t be right.', {'value': value}));
    } else {
      return isoDate(date);
    }
    return null;
  }

  double price() {
    final value = needed('Price');
    if (value.isEmpty) return 0;
    final number = double.tryParse(
        value.replaceAll(RegExp(r'₹|rs\.?|inr|,|/-|\s', caseSensitive: false), ''));
    if (number != null && number.isFinite && number >= 0) return number;
    problems.add(tr('The price "{value}" is not a number.', {'value': value}));
    return 0;
  }

  int? wholeNumber(String column, int max) {
    final value = text(column);
    if (value == null) return null;
    final number = int.tryParse(value);
    if (number != null && number > 0 && number <= max) return number;
    problems.add(tr('{column} must be a whole number from 1 to {max}.',
        {'column': column, 'max': max}));
    return null;
  }
}

/// Day first, as written in India, or year first.
DateTime? _parseDate(String text) {
  const months = 'janfebmaraprmayjunjulaugsepoctnovdec';
  final parts = text.split(RegExp(r'[\s/.,-]+'));
  if (parts.length != 3) return null;
  if (parts[0].length == 4) parts.setAll(0, parts.reversed.toList());
  if (parts[2].length != 4) return null;
  final day = int.tryParse(parts[0]);
  final year = int.tryParse(parts[2]);
  var month = int.tryParse(parts[1]);
  if (month == null && parts[1].length >= 3) {
    final at = months.indexOf(parts[1].substring(0, 3).toLowerCase());
    if (at >= 0 && at % 3 == 0) month = at ~/ 3 + 1;
  }
  if (day == null || month == null || year == null) return null;
  final date = DateTime(year, month, day);
  // 31/02 would otherwise become a day in March.
  return date.day == day && date.month == month ? date : null;
}

Future<ImportPreview> _previewCustomers(List<_Row> rows) async {
  final now = DateTime.now();
  final saved = await CustomerDao().getAll(activeOnly: false);
  final phones = {
    for (final c in saved)
      if (CustomerDao.comparablePhone(c.phone ?? '') case final phone when phone.isNotEmpty)
        phone: c.name,
  };
  final names = {for (final c in saved) _key(c.name)};
  final phonesInFile = <String, int>{};
  final namesInFile = <String, int>{};
  final customers = <Customer>[];
  final duplicates = <SkippedRow>[];
  final errors = <SkippedRow>[];
  for (final row in rows) {
    final name = row.needed('Name');
    final phone = row.phone();
    final skin = row.text('Skin Type');
    final skinType =
        Customer.skinTypes.where((t) => _key(t) == _key(skin ?? '')).firstOrNull;
    if (skin != null && skinType == null) {
      row.problems.add(tr('The skin type must be {list}.', {'list': _list(Customer.skinTypes)}));
    }
    final customer = Customer(
      name: name,
      phone: phone,
      birthDate: row.birthday(now),
      allergies: row.text('Allergies'),
      skinType: skinType,
      hairFormula: row.text('Hair Colour Formula'),
      preferences: row.text('Preferences'),
      notes: row.text('Notes'),
      createdDate: now.toIso8601String(),
    );
    if (row.problems.isNotEmpty) {
      errors.add((row: row.number, name: name, reason: row.problems.join(' ')));
      continue;
    }
    // Two people can share a name, so it only counts when there is no phone.
    final String? reason;
    if (phone != null) {
      final key = CustomerDao.comparablePhone(phone);
      reason = phones.containsKey(key)
          ? tr('This phone number belongs to {value}.', {'value': phones[key]})
          : phonesInFile.containsKey(key)
              ? tr('Same phone number as row {value}.', {'value': phonesInFile[key]})
              : null;
      phonesInFile.putIfAbsent(key, () => row.number);
    } else {
      reason = names.contains(_key(name))
          ? tr('You already have a customer with this name, and the row has no phone number.')
          : namesInFile.containsKey(_key(name))
              ? tr('Same name as row {value}, without a phone number.',
                  {'value': namesInFile[_key(name)]})
              : null;
    }
    namesInFile.putIfAbsent(_key(name), () => row.number);
    if (reason == null) {
      customers.add(customer);
    } else {
      duplicates.add((row: row.number, name: name, reason: reason));
    }
  }
  return ImportPreview(ImportKind.customers,
      customers: customers, duplicates: duplicates, errors: errors);
}

/// What makes a service the same as another one, ignoring case.
(String, String, String) serviceKey(String category, String? type, String name) =>
    (_key(category), _key(type ?? ''), _key(name));

(String, String) serviceTypeKey(String category, String? type) =>
    (_key(category), _key(type ?? ''));

/// Names by id. An inactive category doesn't count: a new one may have the
/// same name.
Future<Map<int, String>> _activeCategories() async =>
    {for (final c in await CategoryDao().getAll(activeOnly: true)) c.id!: c.name};

/// The services of active categories, by [serviceKey], and whether each is active.
Future<Map<(String, String, String), bool>> savedServices() async {
  final categories = await _activeCategories();
  return {
    for (final s in await ServiceDao().getServices(activeOnly: false))
      if (categories[s.categoryId] case final category?)
        serviceKey(category, s.serviceTypeName, s.name): s.isActive,
  };
}

/// The inactive service types of active categories, by [serviceTypeKey].
Future<Set<(String, String)>> inactiveServiceTypes() async {
  final categories = await _activeCategories();
  return {
    for (final t in await ServiceTypeDao().getAll())
      if (categories[t.categoryId] case final category? when !t.isActive)
        serviceTypeKey(category, t.name),
  };
}

Future<ImportPreview> _previewServices(List<_Row> rows) async {
  final hiddenTypes = await inactiveServiceTypes();
  final saved = await savedServices();
  final inFile = <(String, String, String), int>{};
  final services = <ServiceRow>[];
  final duplicates = <SkippedRow>[];
  final errors = <SkippedRow>[];
  for (final row in rows) {
    final service = ServiceRow(
      row.needed('Category'),
      row.text('Service Type'),
      row.needed('Service'),
      row.price(),
      row.wholeNumber('Time Taken', 24 * 60),
      row.wholeNumber('Return After', 3650),
    );
    final key = serviceKey(service.category, service.type, service.name);
    if (hiddenTypes.contains(serviceTypeKey(service.category, service.type))) {
      row.problems.add(tr('The service type "{type}" is inactive. Activate it first.',
          {'type': service.type}));
    }
    if (row.problems.isNotEmpty) {
      errors.add((row: row.number, name: service.name, reason: row.problems.join(' ')));
      continue;
    }
    final reason = switch (saved[key]) {
      true => tr('You already have this service. Its price is not changed.'),
      false => tr('You already have this service, but it is inactive.'),
      null when inFile.containsKey(key) => tr('Same service as row {value}.',
          {'value': inFile[key]}),
      null => null,
    };
    inFile.putIfAbsent(key, () => row.number);
    if (reason == null) {
      services.add(service);
    } else {
      duplicates.add((row: row.number, name: service.name, reason: reason));
    }
  }
  return ImportPreview(ImportKind.services,
      services: services, duplicates: duplicates, errors: errors);
}

/// The cells of the file, as text, numbers and dates.
List<List<Object?>> _readTable((ImportKind, List<int>) file) {
  final (kind, bytes) = file;
  // An Excel file is a zip file, which starts with "PK".
  if (bytes.length < 2 || bytes[0] != 0x50 || bytes[1] != 0x4B) return readCsv(bytes);
  final sheets = [
    for (final sheet in Excel.decodeBytes(bytes).tables.values)
      [
        for (final row in sheet.rows)
          [
            for (final cell in row)
              switch (cell?.value) {
                null => null,
                IntCellValue(:final value) => value,
                DoubleCellValue(:final value) => value,
                DateCellValue(:final year, :final month, :final day) => DateTime(year, month, day),
                DateTimeCellValue(:final year, :final month, :final day) =>
                  DateTime(year, month, day),
                FormulaCellValue(:final formula) => '=$formula',
                final other => '$other',
              },
          ],
      ],
  ];
  // The list may not be on the first sheet.
  return sheets.where((s) => _findHeadings(kind, s) != null).firstOrNull ??
      sheets.firstOrNull ??
      [];
}

/// Splits a CSV file into rows. Handles quotes, and commas, semicolons or tabs
/// between the cells, whichever the first line has most of.
List<List<String>> readCsv(List<int> bytes) {
  String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    text = latin1.decode(bytes); // Older versions of Excel.
  }
  if (text.contains('\u0000')) throw const FormatException('Not a text file');
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  final firstLine = text.split('\n').first;
  final separator = ([',', ';', '\t']
        ..sort((a, b) => b.allMatches(firstLine).length - a.allMatches(firstLine).length))
      .first;
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var inQuotes = false;
  void endCell() {
    row.add(cell.toString());
    cell.clear();
  }

  void endRow() {
    endCell();
    rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (inQuotes) {
      if (char != '"') {
        cell.write(char);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        inQuotes = false;
      }
    } else if (char == '"' && cell.isEmpty) {
      inQuotes = true;
    } else if (char == separator) {
      endCell();
    } else if (char == '\n') {
      endRow();
    } else if (char != '\r') {
      cell.write(char);
    }
  }
  if (inQuotes) throw const FormatException('A quote is not closed');
  if (cell.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}
