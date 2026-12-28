import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import '../models/spreadsheet_data.dart';

class XlsxParser {
  const XlsxParser._();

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
      throw XlsxParserException('XLSX file does not exist: $filePath');
    }

    final int fileSize = await file.length();

    if (fileSize <= 0) {
      throw const XlsxParserException('XLSX file is empty.');
    }

    try {
      final Uint8List bytes = await file.readAsBytes();

      final Archive archive = ZipDecoder().decodeBytes(bytes, verify: true);

      final _ArchiveIndex archiveIndex = _ArchiveIndex(archive);

      final XmlDocument workbookDocument = _readRequiredXml(
        archiveIndex,
        'xl/workbook.xml',
      );

      final XmlDocument relationshipsDocument = _readRequiredXml(
        archiveIndex,
        'xl/_rels/workbook.xml.rels',
      );

      final Map<String, String> relationships = _readWorkbookRelationships(
        relationshipsDocument,
      );

      final List<_SheetReference> sheetReferences = _readSheetReferences(
        workbookDocument: workbookDocument,
        relationships: relationships,
      );

      final List<String> sharedStrings = _readSharedStrings(
        archiveIndex,
        maxCellCharacters: maxCellCharacters,
      );

      final List<SpreadsheetSheet> sheets = <SpreadsheetSheet>[];

      for (final _SheetReference reference in sheetReferences) {
        final ArchiveFile? sheetFile = archiveIndex.find(reference.path);

        if (sheetFile == null) {
          continue;
        }

        final XmlDocument sheetDocument = _parseXml(sheetFile, reference.path);

        final SpreadsheetSheet sheet = _parseSheet(
          document: sheetDocument,
          sheetName: reference.name,
          sharedStrings: sharedStrings,
          maxRows: maxRows,
          maxColumns: maxColumns,
          maxCellCharacters: maxCellCharacters,
        );

        sheets.add(sheet);
      }

      return SpreadsheetData(
        sheets: List<SpreadsheetSheet>.unmodifiable(sheets),
      );
    } on XlsxParserException {
      rethrow;
    } catch (error) {
      throw XlsxParserException('Unable to parse XLSX file: $error');
    }
  }

  static XmlDocument _readRequiredXml(_ArchiveIndex archiveIndex, String path) {
    final ArchiveFile? file = archiveIndex.find(path);

    if (file == null) {
      throw XlsxParserException('Required XLSX entry is missing: $path');
    }

    return _parseXml(file, path);
  }

  static XmlDocument _parseXml(ArchiveFile file, String path) {
    try {
      final Uint8List bytes = _readArchiveBytes(file);

      final String xmlContent = utf8.decode(bytes, allowMalformed: false);

      return XmlDocument.parse(xmlContent);
    } catch (error) {
      throw XlsxParserException(
        'Unable to parse XLSX XML '
        '"$path": $error',
      );
    }
  }

  static Uint8List _readArchiveBytes(ArchiveFile file) {
    final dynamic content = file.content;

    if (content is Uint8List) {
      return content;
    }

    if (content is List<int>) {
      return Uint8List.fromList(content);
    }

    throw XlsxParserException(
      'Unsupported archive content for '
      '"${file.name}".',
    );
  }

  static Map<String, String> _readWorkbookRelationships(XmlDocument document) {
    final Map<String, String> result = <String, String>{};

    for (final XmlElement element
        in document.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'Relationship') {
        continue;
      }

      final String? id = element.getAttribute('Id');

      final String? target = element.getAttribute('Target');

      if (id == null || id.isEmpty || target == null || target.isEmpty) {
        continue;
      }

      result[id] = _normalizeWorkbookTarget(target);
    }

    return result;
  }

  static List<_SheetReference> _readSheetReferences({
    required XmlDocument workbookDocument,
    required Map<String, String> relationships,
  }) {
    final List<_SheetReference> result = <_SheetReference>[];

    for (final XmlElement element
        in workbookDocument.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'sheet') {
        continue;
      }

      final String? name = element.getAttribute('name');

      final String? relationshipId = _attributeByLocalName(element, 'id');

      if (name == null ||
          name.isEmpty ||
          relationshipId == null ||
          relationshipId.isEmpty) {
        continue;
      }

      final String? target = relationships[relationshipId];

      if (target == null || target.isEmpty) {
        continue;
      }

      result.add(_SheetReference(name: name, path: target));
    }

    return result;
  }

  static List<String> _readSharedStrings(
    _ArchiveIndex archiveIndex, {
    required int maxCellCharacters,
  }) {
    final ArchiveFile? file = archiveIndex.find('xl/sharedStrings.xml');

    if (file == null) {
      return const <String>[];
    }

    final XmlDocument document = _parseXml(file, 'xl/sharedStrings.xml');

    final List<String> result = <String>[];

    for (final XmlElement element
        in document.descendants.whereType<XmlElement>()) {
      if (element.name.local != 'si') {
        continue;
      }

      final String value = _readRichText(element);

      result.add(_truncate(value, maxCellCharacters).value);
    }

    return List<String>.unmodifiable(result);
  }

  static SpreadsheetSheet _parseSheet({
    required XmlDocument document,
    required String sheetName,
    required List<String> sharedStrings,
    required int maxRows,
    required int maxColumns,
    required int maxCellCharacters,
  }) {
    final List<List<String>> rows = <List<String>>[];

    int columnCount = 0;
    int fallbackRowIndex = 0;
    bool isTruncated = false;

    final Iterable<XmlElement> rowElements = document.descendants
        .whereType<XmlElement>()
        .where((XmlElement element) => element.name.local == 'row');

    for (final XmlElement rowElement in rowElements) {
      final int rowIndex = _readRowIndex(
        rowElement,
        fallback: fallbackRowIndex,
      );

      fallbackRowIndex = rowIndex + 1;

      if (rowIndex < 0) {
        continue;
      }

      if (rowIndex >= maxRows) {
        isTruncated = true;
        break;
      }

      while (rows.length <= rowIndex) {
        rows.add(<String>[]);
      }

      final List<String> row = rows[rowIndex];

      int fallbackColumnIndex = 0;

      for (final XmlElement cell
          in rowElement.children.whereType<XmlElement>()) {
        if (cell.name.local != 'c') {
          continue;
        }

        final String? reference = cell.getAttribute('r');

        final int columnIndex = reference == null
            ? fallbackColumnIndex
            : _columnIndexFromReference(reference);

        fallbackColumnIndex = columnIndex + 1;

        if (columnIndex < 0) {
          continue;
        }

        if (columnIndex >= maxColumns) {
          isTruncated = true;
          continue;
        }

        while (row.length <= columnIndex) {
          row.add('');
        }

        final _DecodedCell decoded = _decodeCell(
          cell: cell,
          sharedStrings: sharedStrings,
          maxCellCharacters: maxCellCharacters,
        );

        row[columnIndex] = decoded.value;

        if (decoded.isTruncated) {
          isTruncated = true;
        }

        final int currentColumnCount = columnIndex + 1;

        if (currentColumnCount > columnCount) {
          columnCount = currentColumnCount;
        }
      }
    }

    while (rows.isNotEmpty && _isEmptyRow(rows.last)) {
      rows.removeLast();
    }

    return SpreadsheetSheet(
      name: sheetName,
      rows: List<List<String>>.unmodifiable(
        rows.map((List<String> row) => List<String>.unmodifiable(row)),
      ),
      columnCount: columnCount,
      isTruncated: isTruncated,
    );
  }

  static _DecodedCell _decodeCell({
    required XmlElement cell,
    required List<String> sharedStrings,
    required int maxCellCharacters,
  }) {
    final String type = cell.getAttribute('t') ?? '';

    if (type == 'inlineStr') {
      final XmlElement? inlineString = _firstDirectChild(cell, 'is');

      final String value = inlineString == null
          ? ''
          : _readRichText(inlineString);

      return _truncate(value, maxCellCharacters);
    }

    final String rawValue = _firstDirectChild(cell, 'v')?.innerText ?? '';

    switch (type) {
      case 's':
        final int? sharedStringIndex = int.tryParse(rawValue);

        if (sharedStringIndex == null ||
            sharedStringIndex < 0 ||
            sharedStringIndex >= sharedStrings.length) {
          return const _DecodedCell(value: '', isTruncated: false);
        }

        return _truncate(sharedStrings[sharedStringIndex], maxCellCharacters);

      case 'b':
        return _DecodedCell(
          value: rawValue == '1' ? 'TRUE' : 'FALSE',
          isTruncated: false,
        );

      case 'str':
      case 'e':
      case 'd':
        return _truncate(rawValue, maxCellCharacters);

      default:
        return _truncate(rawValue, maxCellCharacters);
    }
  }

  static XmlElement? _firstDirectChild(XmlElement parent, String localName) {
    for (final XmlElement child in parent.children.whereType<XmlElement>()) {
      if (child.name.local == localName) {
        return child;
      }
    }

    return null;
  }

  static String _readRichText(XmlElement parent) {
    final StringBuffer buffer = StringBuffer();

    for (final XmlElement element
        in parent.descendants.whereType<XmlElement>()) {
      if (element.name.local == 't') {
        buffer.write(element.innerText);
      }
    }

    return buffer.toString();
  }

  static int _readRowIndex(XmlElement row, {required int fallback}) {
    final int? oneBasedIndex = int.tryParse(row.getAttribute('r') ?? '');

    if (oneBasedIndex == null || oneBasedIndex <= 0) {
      return fallback;
    }

    return oneBasedIndex - 1;
  }

  static int _columnIndexFromReference(String reference) {
    int value = 0;
    bool foundLetter = false;

    for (int index = 0; index < reference.length; index++) {
      final int code = reference.codeUnitAt(index);

      if (code >= 65 && code <= 90) {
        value = value * 26 + (code - 64);
        foundLetter = true;
        continue;
      }

      if (code >= 97 && code <= 122) {
        value = value * 26 + (code - 96);
        foundLetter = true;
        continue;
      }

      break;
    }

    return foundLetter ? value - 1 : -1;
  }

  static _DecodedCell _truncate(String value, int maxCellCharacters) {
    if (value.length <= maxCellCharacters) {
      return _DecodedCell(value: value, isTruncated: false);
    }

    return _DecodedCell(
      value: value.substring(0, maxCellCharacters),
      isTruncated: true,
    );
  }

  static bool _isEmptyRow(List<String> row) {
    for (final String value in row) {
      if (value.isNotEmpty) {
        return false;
      }
    }

    return true;
  }

  static String? _attributeByLocalName(XmlElement element, String localName) {
    for (final XmlAttribute attribute in element.attributes) {
      if (attribute.name.local == localName) {
        return attribute.value;
      }
    }

    return null;
  }

  static String _normalizeWorkbookTarget(String target) {
    String normalized = target.replaceAll('\\', '/').trim();

    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }

    if (normalized.startsWith('xl/')) {
      return _normalizePath(normalized);
    }

    return _normalizePath('xl/$normalized');
  }

  static String _normalizePath(String path) {
    final List<String> parts = <String>[];

    for (final String part in path.replaceAll('\\', '/').split('/')) {
      if (part.isEmpty || part == '.') {
        continue;
      }

      if (part == '..') {
        if (parts.isNotEmpty) {
          parts.removeLast();
        }

        continue;
      }

      parts.add(part);
    }

    return parts.join('/');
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

class _ArchiveIndex {
  _ArchiveIndex(Archive archive) {
    for (final ArchiveFile file in archive.files) {
      _files[_normalize(file.name)] = file;
    }
  }

  final Map<String, ArchiveFile> _files = <String, ArchiveFile>{};

  ArchiveFile? find(String path) {
    return _files[_normalize(path)];
  }

  String _normalize(String value) {
    String normalized = value.replaceAll('\\', '/').trim();

    while (normalized.startsWith('/')) {
      normalized = normalized.substring(1);
    }

    return normalized;
  }
}

class _SheetReference {
  const _SheetReference({required this.name, required this.path});

  final String name;
  final String path;
}

class _DecodedCell {
  const _DecodedCell({required this.value, required this.isTruncated});

  final String value;
  final bool isTruncated;
}

class XlsxParserException implements Exception {
  const XlsxParserException(this.message);

  final String message;

  @override
  String toString() => message;
}
