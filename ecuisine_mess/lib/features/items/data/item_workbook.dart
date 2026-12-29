import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:ecuisine_mess/shared/services/xlsx_grid.dart';

/// Columns of the item import template, in sheet order.
const itemImportHeaders = [
  'Name',
  'Category',
  'Unit',
  'Status',
];

/// Blank sheet the user fills in, plus one example sheet that is not imported.
List<int> buildItemImportTemplate() {
  return ReportTableFiles.workbookFromRows([
    (name: 'Items', rows: [itemImportHeaders]),
    (
      name: 'Example',
      rows: [
        itemImportHeaders,
        ['Filter Coffee', 'Beverage', 'Cup', 'ACTIVE'],
      ],
    ),
  ]);
}

class ItemImportSheet {
  const ItemImportSheet({required this.rows, required this.errors});

  /// API rows. Each map includes the spreadsheet row number.
  final List<Map<String, dynamic>> rows;
  final List<String> errors;
}

/// Reads the first worksheet of an xlsx file produced by Excel or this app.
ItemImportSheet readItemImportSheet(List<int> bytes) {
  final grid = readFirstWorksheetGrid(bytes);
  if (grid == null) {
    return const ItemImportSheet(
      rows: [],
      errors: ['The workbook has no first worksheet.'],
    );
  }
  if (grid.isEmpty) {
    return const ItemImportSheet(
      rows: [],
      errors: ['The Items sheet is empty.'],
    );
  }

  final headerRow = grid.entries.reduce((a, b) => a.key < b.key ? a : b);
  final columns = <String, int>{};
  headerRow.value.forEach((index, raw) {
    final key = _headerKey(raw);
    if (key != null) columns[key] = index;
  });
  for (final required in ['name', 'category']) {
    if (!columns.containsKey(required)) {
      return ItemImportSheet(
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
    final category = cell('category');
    if (name.isEmpty && category.isEmpty && cell('unit').isEmpty) continue;

    if (name.isEmpty || category.isEmpty) {
      errors.add('Row $rowNumber: name and category are required.');
      continue;
    }
    rows.add({
      'row': rowNumber,
      'name': name,
      'category': category,
      'unit': _blank(cell('unit')),
      'status': _blank(cell('status')),
    });
  }
  if (rows.isEmpty && errors.isEmpty) {
    errors.add('The Items sheet has no data rows.');
  }
  return ItemImportSheet(rows: rows, errors: errors);
}

String? _blank(String value) => value.isEmpty ? null : value;

String? _headerKey(String raw) {
  final key = raw.trim().toLowerCase().replaceAll(RegExp(r'[\s_]+'), ' ');
  return switch (key) {
    'name' || 'item' || 'item name' => 'name',
    'category' || 'category name' => 'category',
    'unit' || 'uom' || 'uom name' => 'unit',
    'status' || 'active' => 'status',
    _ => null,
  };
}
