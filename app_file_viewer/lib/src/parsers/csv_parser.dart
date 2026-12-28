import 'dart:convert';
import 'dart:io';

import '../models/spreadsheet_data.dart';

class CsvParser {
  const CsvParser._();

  static Future<SpreadsheetData> parseFile({
    required String filePath,
    required int maxRows,
    required int maxColumns,
    required int maxCellCharacters,
  }) async {
    _validateLimits(
      maxRows: maxRows,
      maxColumns: maxColumns,
      maxCellCharacters: maxCellCharacters,
    );

    final File file = File(filePath);

    if (!await file.exists()) {
      throw CsvParserException('CSV file does not exist: $filePath');
    }

    final int fileSize = await file.length();

    if (fileSize == 0) {
      return SpreadsheetData(
        sheets: <SpreadsheetSheet>[
          const SpreadsheetSheet(
            name: 'Sheet1',
            rows: <List<String>>[],
            columnCount: 0,
            isTruncated: false,
          ),
        ],
      );
    }

    try {
      final String content = await file.readAsString(encoding: utf8);

      return parseString(
        content: content,
        maxRows: maxRows,
        maxColumns: maxColumns,
        maxCellCharacters: maxCellCharacters,
      );
    } on CsvParserException {
      rethrow;
    } catch (error) {
      throw CsvParserException('Unable to parse CSV file: $error');
    }
  }

  static SpreadsheetData parseString({
    required String content,
    required int maxRows,
    required int maxColumns,
    required int maxCellCharacters,
  }) {
    _validateLimits(
      maxRows: maxRows,
      maxColumns: maxColumns,
      maxCellCharacters: maxCellCharacters,
    );

    if (content.isEmpty) {
      return SpreadsheetData(
        sheets: <SpreadsheetSheet>[
          const SpreadsheetSheet(
            name: 'Sheet1',
            rows: <List<String>>[],
            columnCount: 0,
            isTruncated: false,
          ),
        ],
      );
    }

    final String normalizedContent = _removeUtf8Bom(content);

    final String delimiter = _detectDelimiter(normalizedContent);

    final _CsvParseAccumulator accumulator = _parseContent(
      content: normalizedContent,
      delimiter: delimiter,
      maxRows: maxRows,
      maxColumns: maxColumns,
      maxCellCharacters: maxCellCharacters,
    );

    return SpreadsheetData(
      sheets: <SpreadsheetSheet>[
        SpreadsheetSheet(
          name: 'Sheet1',
          rows: List<List<String>>.unmodifiable(
            accumulator.rows.map(
              (List<String> row) => List<String>.unmodifiable(row),
            ),
          ),
          columnCount: accumulator.columnCount,
          isTruncated: accumulator.isTruncated,
        ),
      ],
    );
  }

  static _CsvParseAccumulator _parseContent({
    required String content,
    required String delimiter,
    required int maxRows,
    required int maxColumns,
    required int maxCellCharacters,
  }) {
    final List<List<String>> rows = <List<String>>[];

    List<String> currentRow = <String>[];
    final StringBuffer currentCell = StringBuffer();

    bool inQuotes = false;
    bool cellTruncated = false;
    bool documentTruncated = false;

    int columnCount = 0;
    int index = 0;

    void appendCharacter(String character) {
      if (currentCell.length < maxCellCharacters) {
        currentCell.write(character);
      } else {
        cellTruncated = true;
        documentTruncated = true;
      }
    }

    void completeCell() {
      if (currentRow.length < maxColumns) {
        currentRow.add(currentCell.toString());
      } else {
        documentTruncated = true;
      }

      currentCell.clear();
      cellTruncated = false;
    }

    bool completeRow() {
      completeCell();

      if (currentRow.length > columnCount) {
        columnCount = currentRow.length;
      }

      if (rows.length < maxRows) {
        rows.add(currentRow);
      } else {
        documentTruncated = true;
        return false;
      }

      currentRow = <String>[];
      return true;
    }

    while (index < content.length) {
      final String character = content[index];

      if (character == '"') {
        if (inQuotes &&
            index + 1 < content.length &&
            content[index + 1] == '"') {
          appendCharacter('"');
          index += 2;
          continue;
        }

        inQuotes = !inQuotes;
        index++;
        continue;
      }

      if (!inQuotes && character == delimiter) {
        completeCell();
        index++;
        continue;
      }

      if (!inQuotes && (character == '\n' || character == '\r')) {
        final bool canContinue = completeRow();

        if (!canContinue) {
          break;
        }

        if (character == '\r' &&
            index + 1 < content.length &&
            content[index + 1] == '\n') {
          index += 2;
        } else {
          index++;
        }

        continue;
      }

      appendCharacter(character);
      index++;
    }

    final bool hasPendingData =
        currentCell.isNotEmpty ||
        currentRow.isNotEmpty ||
        content.endsWith(delimiter);

    if (hasPendingData && rows.length < maxRows) {
      completeCell();

      if (currentRow.length > columnCount) {
        columnCount = currentRow.length;
      }

      rows.add(currentRow);
    } else if (hasPendingData) {
      documentTruncated = true;
    }

    if (cellTruncated) {
      documentTruncated = true;
    }

    return _CsvParseAccumulator(
      rows: rows,
      columnCount: columnCount,
      isTruncated: documentTruncated,
    );
  }

  static String _detectDelimiter(String content) {
    const List<String> candidates = <String>[',', ';', '\t', '|'];

    final List<String> sampleLines = const LineSplitter()
        .convert(content)
        .where((String line) => line.trim().isNotEmpty)
        .take(10)
        .toList(growable: false);

    if (sampleLines.isEmpty) {
      return ',';
    }

    String bestDelimiter = ',';
    double bestScore = -1;

    for (final String candidate in candidates) {
      final List<int> counts = sampleLines
          .map((String line) => _countDelimiterOutsideQuotes(line, candidate))
          .toList(growable: false);

      final int total = counts.fold<int>(
        0,
        (int sum, int value) => sum + value,
      );

      if (total == 0) {
        continue;
      }

      final double average = total / counts.length;

      double variance = 0;

      for (final int count in counts) {
        final double difference = count - average;

        variance += difference * difference;
      }

      variance /= counts.length;

      final double score = average - variance;

      if (score > bestScore) {
        bestScore = score;
        bestDelimiter = candidate;
      }
    }

    return bestDelimiter;
  }

  static int _countDelimiterOutsideQuotes(String line, String delimiter) {
    int count = 0;
    bool inQuotes = false;

    for (int index = 0; index < line.length; index++) {
      final String character = line[index];

      if (character == '"') {
        if (inQuotes && index + 1 < line.length && line[index + 1] == '"') {
          index++;
          continue;
        }

        inQuotes = !inQuotes;
        continue;
      }

      if (!inQuotes && character == delimiter) {
        count++;
      }
    }

    return count;
  }

  static String _removeUtf8Bom(String content) {
    if (content.isNotEmpty && content.codeUnitAt(0) == 0xFEFF) {
      return content.substring(1);
    }

    return content;
  }

  static void _validateLimits({
    required int maxRows,
    required int maxColumns,
    required int maxCellCharacters,
  }) {
    if (maxRows <= 0) {
      throw ArgumentError.value(
        maxRows,
        'maxRows',
        'Must be greater than zero.',
      );
    }

    if (maxColumns <= 0) {
      throw ArgumentError.value(
        maxColumns,
        'maxColumns',
        'Must be greater than zero.',
      );
    }

    if (maxCellCharacters <= 0) {
      throw ArgumentError.value(
        maxCellCharacters,
        'maxCellCharacters',
        'Must be greater than zero.',
      );
    }
  }
}

class _CsvParseAccumulator {
  const _CsvParseAccumulator({
    required this.rows,
    required this.columnCount,
    required this.isTruncated,
  });

  final List<List<String>> rows;
  final int columnCount;
  final bool isTruncated;
}

class CsvParserException implements Exception {
  const CsvParserException(this.message);

  final String message;

  @override
  String toString() => message;
}
