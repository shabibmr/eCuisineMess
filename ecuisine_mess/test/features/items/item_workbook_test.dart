import 'package:ecuisine_mess/features/items/data/item_workbook.dart';
import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('template first sheet has headers and no item rows', () {
    final sheet = readItemImportSheet(buildItemImportTemplate());
    expect(sheet.errors, ['The Items sheet has no data rows.']);
    expect(sheet.rows, isEmpty);
  });

  test('reads a filled Items sheet and skips a blank unit', () {
    final bytes = ReportTableFiles.workbookFromRows([
      (
        name: 'Items',
        rows: [
          itemImportHeaders,
          ['Filter Coffee', 'Beverage', 'Cup', 'ACTIVE'],
          ['', '', '', ''],
          ['Jeera Rice', 'Main', '', ''],
        ],
      ),
    ]);

    final sheet = readItemImportSheet(bytes);
    expect(sheet.errors, isEmpty);
    expect(sheet.rows, hasLength(2));
    expect(sheet.rows.first['name'], 'Filter Coffee');
    expect(sheet.rows.first['category'], 'Beverage');
    expect(sheet.rows.first['unit'], 'Cup');
    expect(sheet.rows.first['status'], 'ACTIVE');
    expect(sheet.rows.first['row'], 2);
    expect(sheet.rows.last['name'], 'Jeera Rice');
    expect(sheet.rows.last['unit'], isNull);
    expect(sheet.rows.last['row'], 4);
  });

  test('a row missing a name is reported and not imported', () {
    final bytes = ReportTableFiles.workbookFromRows([
      (
        name: 'Items',
        rows: [
          itemImportHeaders,
          ['', 'Side', 'Nos', 'ACTIVE'],
        ],
      ),
    ]);

    final sheet = readItemImportSheet(bytes);
    expect(sheet.rows, isEmpty);
    expect(sheet.errors.single, contains('name and category are required'));
  });
}
