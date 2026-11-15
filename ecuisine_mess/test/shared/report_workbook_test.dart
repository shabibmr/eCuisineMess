import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('workbook has one sheet per report with unique names', () {
    final csv = utf8.encode('a|b\n1|2\n');
    final bytes = ReportTableFiles.workbook([
      (name: 'Attendance', csvBytes: csv),
      (name: 'Members/Register', csvBytes: csv),
      (name: 'attendance', csvBytes: csv),
    ]);
    final zip = ZipDecoder().decodeBytes(bytes);
    final names = zip.files.map((f) => f.name).toSet();
    expect(
      names,
      containsAll(['xl/worksheets/sheet1.xml', 'xl/worksheets/sheet3.xml']),
    );
    final wb = utf8.decode(
      zip.findFile('xl/workbook.xml')!.content as List<int>,
    );
    expect(wb, contains('name="Attendance"'));
    expect(wb, contains('name="Members Register"'));
    expect(wb, contains('name="attendance (2)"'));
    expect(wb, contains('r:id="rId3"'));
    final rels = utf8.decode(
      zip.findFile('xl/_rels/workbook.xml.rels')!.content as List<int>,
    );
    expect(rels, contains('Id="rId4"'));
    expect(rels, contains('styles.xml'));
  });

  test('single-sheet xlsx still works', () {
    final bytes = ReportTableFiles.xlsx(
      utf8.encode('a|b\n1|2\n'),
      sheetName: 'X',
    );
    final zip = ZipDecoder().decodeBytes(bytes);
    expect(zip.findFile('xl/worksheets/sheet1.xml'), isNotNull);
  });
}
