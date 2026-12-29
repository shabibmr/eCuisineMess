import 'package:archive/archive.dart';

/// First worksheet of an xlsx file, as 1-based row to 0-based column text.
///
/// Returns null when the workbook has no `xl/worksheets/sheet1.xml`.
Map<int, Map<int, String>>? readFirstWorksheetGrid(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  final shared = _sharedStrings(archive);
  final sheet = archive.findFile('xl/worksheets/sheet1.xml');
  if (sheet == null) return null;
  final xml = String.fromCharCodes(sheet.content as List<int>);
  return _readGrid(xml, shared);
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
