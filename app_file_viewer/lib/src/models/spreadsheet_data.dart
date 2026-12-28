import 'package:flutter/foundation.dart';

@immutable
class SpreadsheetData {
  const SpreadsheetData({required this.sheets});

  final List<SpreadsheetSheet> sheets;

  bool get isEmpty =>
      sheets.isEmpty ||
      sheets.every((SpreadsheetSheet sheet) => sheet.rows.isEmpty);

  int get sheetCount => sheets.length;
}

@immutable
class SpreadsheetSheet {
  const SpreadsheetSheet({
    required this.name,
    required this.rows,
    required this.columnCount,
    this.isTruncated = false,
  });

  final String name;

  final List<List<String>> rows;

  final int columnCount;

  final bool isTruncated;

  int get rowCount => rows.length;
}
