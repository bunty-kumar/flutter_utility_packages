import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_file_config.dart';
import '../models/app_file_type.dart';
import '../models/spreadsheet_data.dart';
import '../workers/spreadsheet_worker.dart';

enum SpreadsheetLoadStatus { idle, loading, loaded, error }

@immutable
class SpreadsheetControllerState {
  const SpreadsheetControllerState({
    this.status = SpreadsheetLoadStatus.idle,
    this.data,
    this.error,
    this.selectedSheetIndex = 0,
    this.currentPage = 0,
    this.rowsPerPage = 50,
    this.firstRowIsHeader = true,
  });

  final SpreadsheetLoadStatus status;

  final SpreadsheetData? data;

  final Object? error;

  final int selectedSheetIndex;

  /// Zero-based page index.
  final int currentPage;

  final int rowsPerPage;

  /// When true, row index 0 is treated as a header
  /// and excluded from pagination calculations.
  final bool firstRowIsHeader;

  bool get isLoading => status == SpreadsheetLoadStatus.loading;

  bool get hasError => status == SpreadsheetLoadStatus.error;

  bool get isLoaded => status == SpreadsheetLoadStatus.loaded;

  SpreadsheetSheet? get selectedSheet {
    final SpreadsheetData? value = data;

    if (value == null || value.sheets.isEmpty) {
      return null;
    }

    if (selectedSheetIndex < 0 || selectedSheetIndex >= value.sheets.length) {
      return null;
    }

    return value.sheets[selectedSheetIndex];
  }

  /// Number of physical rows in the selected sheet,
  /// including the header row when present.
  int get rawRowCount => selectedSheet?.rowCount ?? 0;

  /// First physical sheet-row index containing data.
  ///
  /// Examples:
  /// - no header => 0
  /// - header enabled and sheet non-empty => 1
  int get dataStartRowIndex {
    if (!firstRowIsHeader || rawRowCount == 0) {
      return 0;
    }

    return 1;
  }

  /// Number of actual data rows available for pagination.
  ///
  /// The header row is excluded when
  /// [firstRowIsHeader] is true.
  int get totalRows {
    final int rows = rawRowCount - dataStartRowIndex;

    return rows < 0 ? 0 : rows;
  }

  int get totalPages {
    final int rows = totalRows;

    if (rows <= 0 || rowsPerPage <= 0) {
      return 0;
    }

    return (rows / rowsPerPage).ceil();
  }

  int get safeCurrentPage {
    final int pages = totalPages;

    if (pages <= 0) {
      return 0;
    }

    if (currentPage < 0) {
      return 0;
    }

    if (currentPage >= pages) {
      return pages - 1;
    }

    return currentPage;
  }

  /// Zero-based index inside the data-row collection.
  ///
  /// This does not include the header offset.
  int get firstVisibleDataRowIndex {
    if (totalRows == 0) {
      return 0;
    }

    return safeCurrentPage * rowsPerPage;
  }

  /// Exclusive zero-based end index inside the
  /// data-row collection.
  ///
  /// This does not include the header offset.
  int get lastVisibleDataRowExclusive {
    final int end = firstVisibleDataRowIndex + rowsPerPage;

    return end > totalRows ? totalRows : end;
  }

  /// Physical row index inside [SpreadsheetSheet.rows].
  ///
  /// Header offset is already applied.
  int get firstVisibleRowIndex {
    if (totalRows == 0) {
      return dataStartRowIndex;
    }

    return dataStartRowIndex + firstVisibleDataRowIndex;
  }

  /// Exclusive physical row index inside
  /// [SpreadsheetSheet.rows].
  ///
  /// Header offset is already applied.
  int get lastVisibleRowExclusive {
    if (totalRows == 0) {
      return dataStartRowIndex;
    }

    return dataStartRowIndex + lastVisibleDataRowExclusive;
  }

  List<List<String>> get visibleRows {
    final SpreadsheetSheet? sheet = selectedSheet;

    if (sheet == null || sheet.rows.isEmpty) {
      return const <List<String>>[];
    }

    final int start = firstVisibleRowIndex;

    final int end = lastVisibleRowExclusive;

    if (start < 0 || start >= end || start >= sheet.rows.length) {
      return const <List<String>>[];
    }

    final int safeEnd = end > sheet.rows.length ? sheet.rows.length : end;

    return sheet.rows.sublist(start, safeEnd);
  }

  bool get canGoPrevious => safeCurrentPage > 0;

  bool get canGoNext => safeCurrentPage + 1 < totalPages;

  SpreadsheetControllerState copyWith({
    SpreadsheetLoadStatus? status,
    SpreadsheetData? data,
    Object? error,
    bool clearError = false,
    int? selectedSheetIndex,
    int? currentPage,
    int? rowsPerPage,
    bool? firstRowIsHeader,
  }) {
    return SpreadsheetControllerState(
      status: status ?? this.status,
      data: data ?? this.data,
      error: clearError ? null : error ?? this.error,
      selectedSheetIndex: selectedSheetIndex ?? this.selectedSheetIndex,
      currentPage: currentPage ?? this.currentPage,
      rowsPerPage: rowsPerPage ?? this.rowsPerPage,
      firstRowIsHeader: firstRowIsHeader ?? this.firstRowIsHeader,
    );
  }
}

class SpreadsheetController {
  SpreadsheetController({
    SpreadsheetWorker? worker,
    int initialRowsPerPage = 50,
    bool initialFirstRowIsHeader = true,
  }) : _worker = worker ?? SpreadsheetWorker(),
       _ownsWorker = worker == null,
       state = ValueNotifier<SpreadsheetControllerState>(
         SpreadsheetControllerState(
           rowsPerPage: initialRowsPerPage,
           firstRowIsHeader: initialFirstRowIsHeader,
         ),
       ) {
    if (initialRowsPerPage <= 0) {
      throw ArgumentError.value(
        initialRowsPerPage,
        'initialRowsPerPage',
        'Must be greater than zero.',
      );
    }
  }

  final SpreadsheetWorker _worker;

  final bool _ownsWorker;

  final ValueNotifier<SpreadsheetControllerState> state;

  int _requestId = 0;

  bool _disposed = false;

  String? _lastFilePath;

  AppFileType? _lastFileType;

  AppSpreadsheetConfig? _lastConfig;

  SpreadsheetControllerState get value => state.value;

  Future<void> load({
    required String filePath,
    required AppFileType fileType,
    required AppSpreadsheetConfig config,
  }) async {
    _ensureNotDisposed();

    final int requestId = ++_requestId;

    _lastFilePath = filePath;
    _lastFileType = fileType;
    _lastConfig = config;

    state.value = SpreadsheetControllerState(
      status: SpreadsheetLoadStatus.loading,
      rowsPerPage: config.rowsPerPage,
      firstRowIsHeader: config.firstRowIsHeader,
    );

    try {
      final SpreadsheetData data = await _worker.parse(
        filePath: filePath,
        fileType: fileType,
        config: config,
      );

      if (_disposed || requestId != _requestId) {
        return;
      }

      state.value = SpreadsheetControllerState(
        status: SpreadsheetLoadStatus.loaded,
        data: data,
        selectedSheetIndex: 0,
        currentPage: 0,
        rowsPerPage: config.rowsPerPage,
        firstRowIsHeader: config.firstRowIsHeader,
      );
    } on SpreadsheetWorkerCancelledException {
      // Expected when another file starts loading
      // or the controller is disposed.
      return;
    } catch (error) {
      if (_disposed || requestId != _requestId) {
        return;
      }

      state.value = SpreadsheetControllerState(
        status: SpreadsheetLoadStatus.error,
        error: error,
        rowsPerPage: config.rowsPerPage,
        firstRowIsHeader: config.firstRowIsHeader,
      );
    }
  }

  Future<void> retry() async {
    _ensureNotDisposed();

    final String? filePath = _lastFilePath;

    final AppFileType? fileType = _lastFileType;

    final AppSpreadsheetConfig? config = _lastConfig;

    if (filePath == null || fileType == null || config == null) {
      return;
    }

    await load(filePath: filePath, fileType: fileType, config: config);
  }

  void selectSheet(int sheetIndex) {
    _ensureNotDisposed();

    final SpreadsheetData? data = state.value.data;

    if (data == null || sheetIndex < 0 || sheetIndex >= data.sheets.length) {
      return;
    }

    if (state.value.selectedSheetIndex == sheetIndex) {
      return;
    }

    state.value = state.value.copyWith(
      selectedSheetIndex: sheetIndex,
      currentPage: 0,
      clearError: true,
    );
  }

  void setRowsPerPage(int rowsPerPage) {
    _ensureNotDisposed();

    if (rowsPerPage <= 0) {
      throw ArgumentError.value(
        rowsPerPage,
        'rowsPerPage',
        'Must be greater than zero.',
      );
    }

    if (state.value.rowsPerPage == rowsPerPage) {
      return;
    }

    // Preserve the user's approximate position
    // inside the data rows, not physical sheet rows.
    final int oldFirstVisibleDataRow = state.value.firstVisibleDataRowIndex;

    final int newPage = oldFirstVisibleDataRow ~/ rowsPerPage;

    state.value = state.value.copyWith(
      rowsPerPage: rowsPerPage,
      currentPage: newPage,
    );
  }

  void goToPage(int pageIndex) {
    _ensureNotDisposed();

    final int totalPages = state.value.totalPages;

    if (totalPages <= 0) {
      return;
    }

    final int targetPage = pageIndex.clamp(0, totalPages - 1).toInt();

    if (targetPage == state.value.safeCurrentPage) {
      return;
    }

    state.value = state.value.copyWith(currentPage: targetPage);
  }

  void nextPage() {
    _ensureNotDisposed();

    if (!state.value.canGoNext) {
      return;
    }

    goToPage(state.value.safeCurrentPage + 1);
  }

  void previousPage() {
    _ensureNotDisposed();

    if (!state.value.canGoPrevious) {
      return;
    }

    goToPage(state.value.safeCurrentPage - 1);
  }

  void firstPage() {
    _ensureNotDisposed();

    goToPage(0);
  }

  void lastPage() {
    _ensureNotDisposed();

    final int totalPages = state.value.totalPages;

    if (totalPages <= 0) {
      return;
    }

    goToPage(totalPages - 1);
  }

  Future<void> cancel() async {
    if (_disposed) {
      return;
    }

    _requestId++;

    await _worker.cancel();

    if (!_disposed && state.value.isLoading) {
      state.value = SpreadsheetControllerState(
        status: SpreadsheetLoadStatus.idle,
        rowsPerPage: state.value.rowsPerPage,
        firstRowIsHeader: state.value.firstRowIsHeader,
      );
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError(
        'SpreadsheetController has been '
        'disposed.',
      );
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;

    _requestId++;

    if (_ownsWorker) {
      await _worker.dispose();
    } else {
      await _worker.cancel();
    }

    state.dispose();
  }
}
