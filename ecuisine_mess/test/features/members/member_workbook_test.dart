import 'package:ecuisine_mess/features/members/data/member_workbook.dart';
import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('template first sheet has headers and no member rows', () {
    final sheet = readMemberImportSheet(buildMemberImportTemplate());
    expect(sheet.errors, ['The Members sheet has no data rows.']);
    expect(sheet.rows, isEmpty);
  });

  test('reads a filled Members sheet', () {
    final bytes = ReportTableFiles.workbookFromRows([
      (
        name: 'Members',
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

    final sheet = readMemberImportSheet(bytes);
    expect(sheet.errors, isEmpty);
    expect(sheet.rows, hasLength(1));
    expect(sheet.rows.single['name'], 'Ravi Kumar');
    expect(sheet.rows.single['rfid_tag'], 'E280116060000204');
    expect(sheet.rows.single['grade'], 'Junior');
    expect(sheet.rows.single['validity_start'], '2026-01-01');
    expect(sheet.rows.single['company_name'], 'DIT UAE');
    expect(sheet.rows.single['row'], 2);
  });
}
