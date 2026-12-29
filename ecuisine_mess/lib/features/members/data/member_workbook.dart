import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:ecuisine_mess/shared/services/xlsx_grid.dart';

/// Columns of the member import template, in sheet order.
const memberImportHeaders = [
  'Name',
  'RFID',
  'Phone',
  'Email',
  'Cuisine',
  'Company',
  'Grade',
  'Validity start',
  'Validity end',
  'Status',
];

/// Blank sheet the user fills in, plus one example sheet that is not imported.
List<int> buildMemberImportTemplate() {
  return ReportTableFiles.workbookFromRows([
    (name: 'Members', rows: [memberImportHeaders]),
    (
      name: 'Example',
      rows: [
        memberImportHeaders,
        [
          'Ravi Kumar',
          'E280116060000204',
          '+971501234567',
          'ravi.k@example.com',
          'South Indian',
          'DIT UAE',
          'Junior',
          '2026-01-01',
          '2026-12-31',
          'ACTIVE',
        ],
      ],
    ),
  ]);
}

class MemberImportSheet {
  const MemberImportSheet({required this.rows, required this.errors});

  /// API rows. Each map includes the spreadsheet row number.
  final List<Map<String, dynamic>> rows;
  final List<String> errors;
}

/// Reads the first worksheet of an xlsx file produced by Excel or this app.
MemberImportSheet readMemberImportSheet(List<int> bytes) {
  final grid = readFirstWorksheetGrid(bytes);
  if (grid == null) {
    return const MemberImportSheet(
      rows: [],
      errors: ['The workbook has no first worksheet.'],
    );
  }
  if (grid.isEmpty) {
    return const MemberImportSheet(
      rows: [],
      errors: ['The Members sheet is empty.'],
    );
  }

  final headerRow = grid.entries.reduce((a, b) => a.key < b.key ? a : b);
  final columns = <String, int>{};
  headerRow.value.forEach((index, raw) {
    final key = _headerKey(raw);
    if (key != null) columns[key] = index;
  });
  for (final required in ['name', 'rfid', 'validity_start', 'validity_end']) {
    if (!columns.containsKey(required)) {
      return MemberImportSheet(
        rows: [],
        errors: [
          'Missing column "$required". Download the template and keep its header row.',
        ],
      );
    }
  }

  final rows = <Map<String, dynamic>>[];
  final errors = <String>[];
  final sorted = grid.keys.toList()..sort();
  for (final rowNumber in sorted) {
    if (rowNumber == headerRow.key) continue;
    final cells = grid[rowNumber]!;
    String cell(String key) {
      final index = columns[key];
      if (index == null) return '';
      return (cells[index] ?? '').trim();
    }

    final name = cell('name');
    final rfid = cell('rfid');
    if (name.isEmpty && rfid.isEmpty) continue;

    final start = _asIsoDate(cell('validity_start'));
    final end = _asIsoDate(cell('validity_end'));
    if (name.isEmpty || rfid.isEmpty || start == null || end == null) {
      errors.add(
        'Row $rowNumber: name, RFID, and both validity dates (YYYY-MM-DD) are required.',
      );
      continue;
    }
    rows.add({
      'row': rowNumber,
      'name': name,
      'rfid_tag': rfid,
      'phone': _blank(cell('phone')),
      'email': _blank(cell('email')),
      'cuisine': _blank(cell('cuisine')),
      'company_name': _blank(cell('company')),
      'grade': _blank(cell('grade')),
      'validity_start': start,
      'validity_end': end,
      'status': _blank(cell('status')),
    });
  }
  if (rows.isEmpty && errors.isEmpty) {
    errors.add('The Members sheet has no data rows.');
  }
  return MemberImportSheet(rows: rows, errors: errors);
}

String? _blank(String value) => value.isEmpty ? null : value;

String? _headerKey(String raw) {
  final key = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ');
  return switch (key) {
    'name' => 'name',
    'rfid' || 'rfid tag' => 'rfid',
    'phone' => 'phone',
    'email' => 'email',
    'cuisine' || 'cuisine name' => 'cuisine',
    'company' || 'company name' => 'company',
    'grade' => 'grade',
    'validity start' => 'validity_start',
    'validity end' => 'validity_end',
    'status' => 'status',
    _ => null,
  };
}

String? _asIsoDate(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');
  final match = iso.firstMatch(text);
  if (match != null) return '${match[1]}-${match[2]}-${match[3]}';
  final serial = num.tryParse(text);
  if (serial != null && serial > 20000 && serial < 80000) {
    final date = DateTime(1899, 12, 30).add(Duration(days: serial.floor()));
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
  return null;
}
