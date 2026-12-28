import 'package:flutter/material.dart';
import 'package:native_pdf_viewer/native_pdf_viewer.dart';

@immutable
class AppFileConfig {
  const AppFileConfig({
    this.maxFileSizeBytes = 100 * 1024 * 1024,
    this.enableRemoteCache = true,
    this.connectionTimeout = const Duration(seconds: 20),
    this.receiveTimeout = const Duration(seconds: 60),
    this.image = const AppImageConfig(),
    this.spreadsheet = const AppSpreadsheetConfig(),
    this.pdf = const NativePdfViewConfig(),
  }) : assert(maxFileSizeBytes > 0);

  final int maxFileSizeBytes;
  final bool enableRemoteCache;
  final Duration connectionTimeout;
  final Duration receiveTimeout;

  final AppImageConfig image;
  final AppSpreadsheetConfig spreadsheet;
  final NativePdfViewConfig pdf;
}

@immutable
class AppImageConfig {
  const AppImageConfig({
    this.fit = BoxFit.contain,
    this.backgroundColor = Colors.transparent,
    this.enableZoom = true,
    this.enablePan = true,
    this.enableDoubleTapZoom = true,
    this.minScale = 1.0,
    this.maxScale = 5.0,
    this.doubleTapScale = 2.5,
    this.filterQuality = FilterQuality.medium,
  }) : assert(minScale > 0),
       assert(maxScale >= minScale),
       assert(doubleTapScale > 0);

  final BoxFit fit;
  final Color backgroundColor;

  final bool enableZoom;
  final bool enablePan;
  final bool enableDoubleTapZoom;

  final double minScale;
  final double maxScale;
  final double doubleTapScale;

  final FilterQuality filterQuality;
}

@immutable
class AppSpreadsheetConfig {
  const AppSpreadsheetConfig({
    this.backgroundColor = Colors.white,
    this.firstRowIsHeader = true,
    this.showRowNumbers = true,
    this.enableSheetSelector = true,
    this.enablePagination = true,
    this.rowsPerPage = 50,
    this.rowsPerPageOptions = const <int>[25, 50, 100, 200],

    // Large-file behavior
    this.inMemoryRowThreshold = 10000,
    this.workerPageSize = 100,
    this.maxCachedPages = 5,

    // Safety
    // this.maxRows = 250000,
    // this.maxColumns = 16384,
    // this.maxCellCharacters = 10000,
    this.maxRows = 50000,
    this.maxColumns = 500,
    this.maxCellCharacters = 10000,

    // UI
    this.rowHeight = 44,
    this.headerHeight = 72,
    this.rowNumberWidth = 56,
    this.minColumnWidth = 120,
    this.maxColumnWidth = 320,
    this.cellPadding = const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    this.showScrollbar = true,
    this.wrapCellText = false,
    this.maxCellLines = 1,
    this.headerColor,
    this.dividerColor,
    this.headerTextStyle,
    this.cellTextStyle,
  }) : assert(rowsPerPage > 0),
       assert(inMemoryRowThreshold > 0),
       assert(workerPageSize > 0),
       assert(maxCachedPages > 0),
       assert(maxRows > 0),
       assert(maxColumns > 0),
       assert(maxCellCharacters > 0),
       assert(rowHeight > 0),
       assert(headerHeight > 0),
       assert(rowNumberWidth > 0),
       assert(minColumnWidth > 0),
       assert(maxColumnWidth >= minColumnWidth),
       assert(maxCellLines > 0);

  final Color backgroundColor;

  final bool firstRowIsHeader;
  final bool showRowNumbers;
  final bool enableSheetSelector;

  final bool enablePagination;
  final int rowsPerPage;
  final List<int> rowsPerPageOptions;

  final int inMemoryRowThreshold;
  final int workerPageSize;
  final int maxCachedPages;

  final int maxRows;
  final int maxColumns;
  final int maxCellCharacters;

  final double rowHeight;
  final double headerHeight;
  final double rowNumberWidth;
  final double minColumnWidth;
  final double maxColumnWidth;

  final EdgeInsets cellPadding;

  final bool showScrollbar;
  final bool wrapCellText;
  final int maxCellLines;

  final Color? headerColor;
  final Color? dividerColor;

  final TextStyle? headerTextStyle;
  final TextStyle? cellTextStyle;
}
