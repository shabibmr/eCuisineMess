import 'package:archive/archive.dart';
import 'package:ecuisine_mess/shared/services/report_table_files.dart';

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
  final archive = ZipDecoder().decodeBytes(bytes);
  final shared = _sharedStrings(archive);
  final sheet = archive.findFile('xl/worksheets/sheet1.xml');
  if (sheet == null) {
    return const MemberImportSheet(
      rows: [],
      errors: ['The workbook has no first worksheet.'],
    );
  }
  final xml = String.fromCharCodes(sheet.content as List<int>);
  final grid = _readGrid(xml, shared);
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

List<String> _sharedStrings(Archive archive) {
  final file = archive.findFile('xl/sharedStrings.xml');
  if (file == null) return const [];
  final xml = String.fromCharCodes(file.content as List<int>);
  final items = RegExp(r'<si\b[^>]*>(.*?)</si>', dotAll: true).allMatches(xml);
  return [
    for (final item in items) _textNodes(item.group(1) ?? ''),
  ];
}

Map<int, Map<int, String>> _readGrid(String xml, List<String> shared) {
  final grid = <int, Map<int, String>>{};
  final rows = RegExp(
    r'<row\b([^>]*)>(.*?)</row>',
    dotAll: true,
  ).allMatches(xml);
  var fallbackRow = 1;
  for (final row in rows) {
    final attrs = row.group(1) ?? '';
    final rowNumber =
        int.tryParse(RegExp(r'\br="(\d+)"').firstMatch(attrs)?.group(1) ?? '') ??
        fallbackRow;
    fallbackRow = rowNumber + 1;
    final cells = <int, String>{};
    final cellMatches = RegExp(
      r'<c\b([^>]*)>(.*?)</c>',
      dotAll: true,
    ).allMatches(row.group(2) ?? '');
    var fallbackCol = 0;
    for (final cell in cellMatches) {
      final cellAttrs = cell.group(1) ?? '';
      final ref = RegExp(r'\br="([A-Z]+)\d+"').firstMatch(cellAttrs)?.group(1);
      final column = ref == null ? fallbackCol : _columnIndex(ref);
      fallbackCol = column + 1;
      cells[column] = _cellText(cellAttrs, cell.group(2) ?? '', shared);
    }
    if (cells.isNotEmpty) grid[rowNumber] = cells;
  }
  return grid;
}

String _cellText(String attrs, String inner, List<String> shared) {
  final type = RegExp(r'\bt="([^"]+)"').firstMatch(attrs)?.group(1);
  if (type == 'inlineStr') return _textNodes(inner);
  if (type == 's') {
    final index = int.tryParse(_valueNode(inner)) ?? -1;
    if (index >= 0 && index < shared.length) return shared[index];
    return '';
  }
  return _decode(_valueNode(inner));
}

String _valueNode(String inner) {
  return RegExp(r'<v[^>]*>(.*?)</v>', dotAll: true).firstMatch(inner)?.group(1) ??
      '';
}

String _textNodes(String xml) {
  final parts = RegExp(r'<t\b[^>]*>(.*?)</t>', dotAll: true)
      .allMatches(xml)
      .map((m) => _decode(m.group(1) ?? ''));
  return parts.join();
}

String _decode(String value) => value
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

int _columnIndex(String letters) {
  var index = 0;
  for (final code in letters.codeUnits) {
    index = index * 26 + (code - 64);
  }
  return index - 1;
}
