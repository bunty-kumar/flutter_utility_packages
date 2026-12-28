import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/spreadsheet_controller.dart';
import '../models/app_file_config.dart';
import '../models/app_file_type.dart';
import '../models/spreadsheet_data.dart';

class SpreadsheetFilePreview extends StatefulWidget {
  const SpreadsheetFilePreview({
    super.key,
    required this.filePath,
    required this.fileType,
    this.config = const AppSpreadsheetConfig(),
    this.controller,
    this.onLoaded,
    this.onError,
  });

  final String filePath;
  final AppFileType fileType;
  final AppSpreadsheetConfig config;

  /// Optional externally managed controller.
  ///
  /// When null, this widget creates and disposes
  /// its own controller.
  final SpreadsheetController? controller;

  final ValueChanged<SpreadsheetData>? onLoaded;
  final ValueChanged<Object>? onError;

  @override
  State<SpreadsheetFilePreview> createState() => _SpreadsheetFilePreviewState();
}

class _SpreadsheetFilePreviewState extends State<SpreadsheetFilePreview> {
  late SpreadsheetController _controller;

  late bool _ownsController;

  late ScrollController _headerHorizontalController;
  late ScrollController _bodyHorizontalController;
  late ScrollController _verticalController;

  bool _syncingHorizontalScroll = false;

  SpreadsheetLoadStatus? _lastStatus;

  @override
  void initState() {
    super.initState();

    _createScrollControllers();
    _attachController();
    _load();
  }

  @override
  void didUpdateWidget(covariant SpreadsheetFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool controllerChanged = oldWidget.controller != widget.controller;

    if (controllerChanged) {
      _detachController();
      _attachController();
    }

    final bool sourceChanged =
        oldWidget.filePath != widget.filePath ||
        oldWidget.fileType != widget.fileType;

    final bool configChanged = oldWidget.config != widget.config;

    if (controllerChanged || sourceChanged || configChanged) {
      _resetScrollPosition();
      _load();
    }
  }

  void _createScrollControllers() {
    _headerHorizontalController = ScrollController();

    _bodyHorizontalController = ScrollController();

    _verticalController = ScrollController();

    _headerHorizontalController.addListener(_syncHeaderToBody);

    _bodyHorizontalController.addListener(_syncBodyToHeader);
  }

  void _attachController() {
    _ownsController = widget.controller == null;

    _controller =
        widget.controller ??
        SpreadsheetController(initialRowsPerPage: widget.config.rowsPerPage);

    _lastStatus = _controller.value.status;

    _controller.state.addListener(_handleControllerStateChanged);
  }

  void _detachController() {
    _controller.state.removeListener(_handleControllerStateChanged);

    if (_ownsController) {
      unawaited(_controller.dispose());
    }
  }

  void _handleControllerStateChanged() {
    final SpreadsheetControllerState state = _controller.value;

    final SpreadsheetLoadStatus previousStatus =
        _lastStatus ?? SpreadsheetLoadStatus.idle;

    _lastStatus = state.status;

    if (state.status == previousStatus) {
      return;
    }

    if (state.status == SpreadsheetLoadStatus.loaded) {
      final SpreadsheetData? data = state.data;

      if (data != null) {
        widget.onLoaded?.call(data);
      }
    }

    if (state.status == SpreadsheetLoadStatus.error && state.error != null) {
      widget.onError?.call(state.error!);
    }
  }

  void _load() {
    if (!widget.fileType.isSpreadsheet) {
      final Object error = ArgumentError(
        'SpreadsheetFilePreview supports '
        'only CSV and XLSX files. '
        'Received: ${widget.fileType.name}',
      );

      widget.onError?.call(error);
      return;
    }

    unawaited(
      _controller.load(
        filePath: widget.filePath,
        fileType: widget.fileType,
        config: widget.config,
      ),
    );
  }

  void _syncHeaderToBody() {
    if (_syncingHorizontalScroll) {
      return;
    }

    if (!_headerHorizontalController.hasClients ||
        !_bodyHorizontalController.hasClients) {
      return;
    }

    _syncingHorizontalScroll = true;

    try {
      final double target = _headerHorizontalController.offset.clamp(
        _bodyHorizontalController.position.minScrollExtent,
        _bodyHorizontalController.position.maxScrollExtent,
      );

      if ((_bodyHorizontalController.offset - target).abs() > 0.5) {
        _bodyHorizontalController.jumpTo(target);
      }
    } finally {
      _syncingHorizontalScroll = false;
    }
  }

  void _syncBodyToHeader() {
    if (_syncingHorizontalScroll) {
      return;
    }

    if (!_headerHorizontalController.hasClients ||
        !_bodyHorizontalController.hasClients) {
      return;
    }

    _syncingHorizontalScroll = true;

    try {
      final double target = _bodyHorizontalController.offset.clamp(
        _headerHorizontalController.position.minScrollExtent,
        _headerHorizontalController.position.maxScrollExtent,
      );

      if ((_headerHorizontalController.offset - target).abs() > 0.5) {
        _headerHorizontalController.jumpTo(target);
      }
    } finally {
      _syncingHorizontalScroll = false;
    }
  }

  void _resetScrollPosition() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }

      if (_headerHorizontalController.hasClients) {
        _headerHorizontalController.jumpTo(0);
      }

      if (_bodyHorizontalController.hasClients) {
        _bodyHorizontalController.jumpTo(0);
      }

      if (_verticalController.hasClients) {
        _verticalController.jumpTo(0);
      }
    });
  }

  void _handleSheetChanged(int index) {
    _controller.selectSheet(index);
    _resetScrollPosition();
  }

  void _handleRowsPerPageChanged(int? rowsPerPage) {
    if (rowsPerPage == null) {
      return;
    }

    _controller.setRowsPerPage(rowsPerPage);
    _resetVerticalScroll();
  }

  void _goToPreviousPage() {
    _controller.previousPage();
    _resetVerticalScroll();
  }

  void _goToNextPage() {
    _controller.nextPage();
    _resetVerticalScroll();
  }

  void _goToFirstPage() {
    _controller.firstPage();
    _resetVerticalScroll();
  }

  void _goToLastPage() {
    _controller.lastPage();
    _resetVerticalScroll();
  }

  void _resetVerticalScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_verticalController.hasClients) {
        return;
      }

      _verticalController.jumpTo(0);
    });
  }

  @override
  void dispose() {
    _detachController();

    _headerHorizontalController.removeListener(_syncHeaderToBody);

    _bodyHorizontalController.removeListener(_syncBodyToHeader);

    _headerHorizontalController.dispose();
    _bodyHorizontalController.dispose();
    _verticalController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.config.backgroundColor,
      child: ValueListenableBuilder<SpreadsheetControllerState>(
        valueListenable: _controller.state,
        builder:
            (
              BuildContext context,
              SpreadsheetControllerState state,
              Widget? child,
            ) {
              return switch (state.status) {
                SpreadsheetLoadStatus.idle => const _SpreadsheetIdleView(),

                SpreadsheetLoadStatus.loading =>
                  const _SpreadsheetLoadingView(),

                SpreadsheetLoadStatus.error => _SpreadsheetErrorView(
                  error: state.error,
                  onRetry: () {
                    unawaited(_controller.retry());
                  },
                ),

                SpreadsheetLoadStatus.loaded => _buildLoadedView(
                  context,
                  state,
                ),
              };
            },
      ),
    );
  }

  Widget _buildLoadedView(
    BuildContext context,
    SpreadsheetControllerState state,
  ) {
    final SpreadsheetData? data = state.data;

    if (data == null || data.isEmpty) {
      return const _SpreadsheetEmptyView();
    }

    final SpreadsheetSheet? sheet = state.selectedSheet;

    if (sheet == null) {
      return const _SpreadsheetEmptyView();
    }

    return Column(
      children: <Widget>[
        if (widget.config.enableSheetSelector && data.sheetCount > 1)
          _SheetSelector(
            sheets: data.sheets,
            selectedIndex: state.selectedSheetIndex,
            onSelected: _handleSheetChanged,
          ),

        if (sheet.isTruncated) const _TruncatedDataBanner(),

        Expanded(
          child: _SpreadsheetTable(
            sheet: sheet,
            state: state,
            config: widget.config,
            headerHorizontalController: _headerHorizontalController,
            bodyHorizontalController: _bodyHorizontalController,
            verticalController: _verticalController,
          ),
        ),

        if (widget.config.enablePagination && state.totalPages > 0)
          _PaginationBar(
            state: state,
            config: widget.config,
            onRowsPerPageChanged: _handleRowsPerPageChanged,
            onFirstPage: _goToFirstPage,
            onPreviousPage: _goToPreviousPage,
            onNextPage: _goToNextPage,
            onLastPage: _goToLastPage,
          ),
      ],
    );
  }
}

class _SpreadsheetTable extends StatelessWidget {
  const _SpreadsheetTable({
    required this.sheet,
    required this.state,
    required this.config,
    required this.headerHorizontalController,
    required this.bodyHorizontalController,
    required this.verticalController,
  });

  final SpreadsheetSheet sheet;
  final SpreadsheetControllerState state;
  final AppSpreadsheetConfig config;

  final ScrollController headerHorizontalController;
  final ScrollController bodyHorizontalController;
  final ScrollController verticalController;

  @override
  Widget build(BuildContext context) {
    final _SpreadsheetLayout layout = _SpreadsheetLayout.resolve(
      sheet: sheet,
      config: config,
    );

    final List<String>? headerRow = _resolveHeaderRow(sheet, config);

    final List<_VisibleSpreadsheetRow> visibleRows = _resolveVisibleRows(
      state: state,
      config: config,
    );

    final Color dividerColor =
        config.dividerColor ?? Theme.of(context).dividerColor;

    return Column(
      children: <Widget>[
        if (headerRow != null)
          SizedBox(
            height: config.headerHeight,
            child: SingleChildScrollView(
              controller: headerHorizontalController,
              scrollDirection: Axis.horizontal,
              child: _SpreadsheetHeaderRow(
                values: headerRow,
                layout: layout,
                config: config,
                dividerColor: dividerColor,
              ),
            ),
          ),

        Expanded(
          child: Scrollbar(
            controller: bodyHorizontalController,
            thumbVisibility: config.showScrollbar,
            trackVisibility: config.showScrollbar,
            interactive: true,
            scrollbarOrientation: ScrollbarOrientation.bottom,
            notificationPredicate: (ScrollNotification notification) {
              return notification.metrics.axis == Axis.horizontal;
            },
            child: SingleChildScrollView(
              controller: bodyHorizontalController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: layout.totalWidth,
                child: Scrollbar(
                  controller: verticalController,
                  thumbVisibility: config.showScrollbar,
                  trackVisibility: config.showScrollbar,
                  interactive: true,
                  scrollbarOrientation: ScrollbarOrientation.right,
                  notificationPredicate: (ScrollNotification notification) {
                    return notification.metrics.axis == Axis.vertical;
                  },
                  child: ListView.builder(
                    controller: verticalController,

                    // Keep itemExtent removed because
                    // your rows now have dynamic height.
                    itemCount: visibleRows.length,

                    itemBuilder: (BuildContext context, int index) {
                      final _VisibleSpreadsheetRow row = visibleRows[index];

                      return _SpreadsheetBodyRow(
                        row: row.values,
                        absoluteRowIndex: row.absoluteRowIndex,
                        layout: layout,
                        config: config,
                        dividerColor: dividerColor,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        // Expanded(
        //   child: Scrollbar(
        //     controller: verticalController,
        //     thumbVisibility: config.showScrollbar,
        //     trackVisibility: config.showScrollbar,
        //     interactive: true,
        //     child: Scrollbar(
        //       controller: bodyHorizontalController,
        //       thumbVisibility: config.showScrollbar,
        //       trackVisibility: config.showScrollbar,
        //       interactive: true,
        //       notificationPredicate: (ScrollNotification notification) {
        //         return notification.metrics.axis == Axis.horizontal;
        //       },
        //       child: SingleChildScrollView(
        //         controller: bodyHorizontalController,
        //         scrollDirection: Axis.horizontal,
        //         child: SizedBox(
        //           width: layout.totalWidth,
        //           child: ListView.builder(
        //             controller: verticalController,
        //             // itemExtent: config.wrapCellText ? null : config.rowHeight,
        //             itemCount: visibleRows.length,
        //             itemBuilder: (BuildContext context, int index) {
        //               final _VisibleSpreadsheetRow row = visibleRows[index];
        //
        //               return _SpreadsheetBodyRow(
        //                 row: row.values,
        //                 absoluteRowIndex: row.absoluteRowIndex,
        //                 layout: layout,
        //                 config: config,
        //                 dividerColor: dividerColor,
        //               );
        //             },
        //           ),
        //         ),
        //       ),
        //     ),
        //   ),
        // ),
      ],
    );
  }

  static List<String>? _resolveHeaderRow(
    SpreadsheetSheet sheet,
    AppSpreadsheetConfig config,
  ) {
    if (!config.firstRowIsHeader || sheet.rows.isEmpty) {
      return null;
    }

    return sheet.rows.first;
  }

  static List<_VisibleSpreadsheetRow> _resolveVisibleRows({
    required SpreadsheetControllerState state,
    required AppSpreadsheetConfig config,
  }) {
    final SpreadsheetSheet? sheet = state.selectedSheet;

    if (sheet == null || sheet.rows.isEmpty) {
      return const <_VisibleSpreadsheetRow>[];
    }

    final int start = config.enablePagination
        ? state.firstVisibleRowIndex
        : state.dataStartRowIndex;

    final int end = config.enablePagination
        ? state.lastVisibleRowExclusive
        : sheet.rows.length;

    final int safeStart = start.clamp(0, sheet.rows.length).toInt();

    final int safeEnd = end.clamp(safeStart, sheet.rows.length).toInt();

    final List<_VisibleSpreadsheetRow> rows = <_VisibleSpreadsheetRow>[];

    for (int index = safeStart; index < safeEnd; index++) {
      rows.add(
        _VisibleSpreadsheetRow(
          absoluteRowIndex: index,
          values: sheet.rows[index],
        ),
      );
    }

    return rows;
  }
}

/*
class _SpreadsheetTable extends StatelessWidget {
  const _SpreadsheetTable({
    required this.sheet,
    required this.state,
    required this.config,
    required this.headerHorizontalController,
    required this.bodyHorizontalController,
    required this.verticalController,
  });

  final SpreadsheetSheet sheet;
  final SpreadsheetControllerState state;
  final AppSpreadsheetConfig config;

  final ScrollController headerHorizontalController;

  final ScrollController bodyHorizontalController;

  final ScrollController verticalController;

  @override
  Widget build(BuildContext context) {
    final _SpreadsheetLayout layout = _SpreadsheetLayout.resolve(
      sheet: sheet,
      config: config,
    );

    final List<String>? headerRow = _resolveHeaderRow(sheet, config);

    final List<_VisibleSpreadsheetRow> visibleRows = _resolveVisibleRows(
      state: state,
      config: config,
    );

    final Color dividerColor =
        config.dividerColor ?? Theme.of(context).dividerColor;

    return Column(
      children: <Widget>[
        if (headerRow != null)
          SizedBox(
            height: config.headerHeight,
            child: SingleChildScrollView(
              controller: headerHorizontalController,
              scrollDirection: Axis.horizontal,
              child: _SpreadsheetHeaderRow(
                values: headerRow,
                layout: layout,
                config: config,
                dividerColor: dividerColor,
              ),
            ),
          ),

        Expanded(
          child: Scrollbar(
            controller: verticalController,
            thumbVisibility: config.showScrollbar,
            child: SingleChildScrollView(
              controller: bodyHorizontalController,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: layout.totalWidth,
                child: ListView.builder(
                  controller: verticalController,
                  itemExtent: config.wrapCellText ? null : config.rowHeight,
                  itemCount: visibleRows.length,
                  itemBuilder: (BuildContext context, int index) {
                    final _VisibleSpreadsheetRow row = visibleRows[index];

                    return _SpreadsheetBodyRow(
                      row: row.values,
                      absoluteRowIndex: row.absoluteRowIndex,
                      layout: layout,
                      config: config,
                      dividerColor: dividerColor,
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static List<String>? _resolveHeaderRow(
    SpreadsheetSheet sheet,
    AppSpreadsheetConfig config,
  ) {
    if (!config.firstRowIsHeader || sheet.rows.isEmpty) {
      return null;
    }

    return sheet.rows.first;
  }

  static List<_VisibleSpreadsheetRow> _resolveVisibleRows({
    required SpreadsheetControllerState state,
    required AppSpreadsheetConfig config,
  }) {
    final SpreadsheetSheet? sheet = state.selectedSheet;

    if (sheet == null || sheet.rows.isEmpty) {
      return const <_VisibleSpreadsheetRow>[];
    }

    final int start = config.enablePagination
        ? state.firstVisibleRowIndex
        : state.dataStartRowIndex;

    final int end = config.enablePagination
        ? state.lastVisibleRowExclusive
        : sheet.rows.length;

    final int safeStart = start.clamp(0, sheet.rows.length).toInt();

    final int safeEnd = end.clamp(safeStart, sheet.rows.length).toInt();

    final List<_VisibleSpreadsheetRow> rows = <_VisibleSpreadsheetRow>[];

    for (int index = safeStart; index < safeEnd; index++) {
      rows.add(
        _VisibleSpreadsheetRow(
          absoluteRowIndex: index,
          values: sheet.rows[index],
        ),
      );
    }

    return rows;
  }
}
*/

class _SpreadsheetHeaderRow extends StatelessWidget {
  const _SpreadsheetHeaderRow({
    required this.values,
    required this.layout,
    required this.config,
    required this.dividerColor,
  });

  final List<String> values;
  final _SpreadsheetLayout layout;
  final AppSpreadsheetConfig config;
  final Color dividerColor;

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor =
        config.headerColor ??
        Theme.of(context).colorScheme.surfaceContainerHighest;

    final TextStyle textStyle =
        config.headerTextStyle ??
        Theme.of(context).textTheme.labelLarge ??
        const TextStyle(fontWeight: FontWeight.w600);

    return ColoredBox(
      color: backgroundColor,
      child: Row(
        children: <Widget>[
          if (config.showRowNumbers)
            _SpreadsheetCell(
              width: config.rowNumberWidth,
              height: config.headerHeight,
              value: '#',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,
              maxLines: 1,
              wrapText: false,
              alignment: Alignment.center,
            ),

          for (
            int columnIndex = 0;
            columnIndex < layout.columnCount;
            columnIndex++
          )
            _SpreadsheetCell(
              width: layout.columnWidth,
              height: config.headerHeight,
              value: columnIndex < values.length ? values[columnIndex] : '',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,

              // Header-only behavior.
              maxLines: 3,
              wrapText: true,

              alignment: Alignment.centerLeft,
            ),
        ],
      ),
    );
  }
}

/*
class _SpreadsheetHeaderRow extends StatelessWidget {
  const _SpreadsheetHeaderRow({
    required this.values,
    required this.layout,
    required this.config,
    required this.dividerColor,
  });

  final List<String> values;
  final _SpreadsheetLayout layout;
  final AppSpreadsheetConfig config;
  final Color dividerColor;

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor =
        config.headerColor ??
        Theme.of(context).colorScheme.surfaceContainerHighest;

    final TextStyle textStyle =
        config.headerTextStyle ??
        Theme.of(context).textTheme.labelLarge ??
        const TextStyle(fontWeight: FontWeight.w600);

    return ColoredBox(
      color: backgroundColor,
      child: Row(
        children: <Widget>[
          if (config.showRowNumbers)
            _SpreadsheetCell(
              width: config.rowNumberWidth,
              height: config.headerHeight,
              value: '#',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,
              maxLines: 1,
              wrapText: false,
              alignment: Alignment.center,
            ),

          for (
            int columnIndex = 0;
            columnIndex < layout.columnCount;
            columnIndex++
          )
            _SpreadsheetCell(
              width: layout.columnWidth,
              height: config.headerHeight,
              value: columnIndex < values.length ? values[columnIndex] : '',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,
              maxLines: config.maxCellLines,
              wrapText: config.wrapCellText,
              alignment: Alignment.centerLeft,
            ),
        ],
      ),
    );
  }
}
*/

class _SpreadsheetBodyRow extends StatelessWidget {
  const _SpreadsheetBodyRow({
    required this.row,
    required this.absoluteRowIndex,
    required this.layout,
    required this.config,
    required this.dividerColor,
  });

  final List<String> row;
  final int absoluteRowIndex;
  final _SpreadsheetLayout layout;
  final AppSpreadsheetConfig config;
  final Color dividerColor;

  @override
  Widget build(BuildContext context) {
    final TextStyle textStyle =
        config.cellTextStyle ??
        Theme.of(context).textTheme.bodyMedium ??
        const TextStyle();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (config.showRowNumbers)
            _SpreadsheetCell(
              width: config.rowNumberWidth,
              height: null,
              minHeight: config.rowHeight,
              value: '${absoluteRowIndex + 1}',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,
              maxLines: 1,
              wrapText: false,
              alignment: Alignment.center,
            ),

          for (
            int columnIndex = 0;
            columnIndex < layout.columnCount;
            columnIndex++
          )
            _SpreadsheetCell(
              width: layout.columnWidth,
              height: null,
              minHeight: config.rowHeight,
              value: columnIndex < row.length ? row[columnIndex] : '',
              padding: config.cellPadding,
              textStyle: textStyle,
              dividerColor: dividerColor,

              // Full content wraps.
              maxLines: null,
              wrapText: true,

              alignment: Alignment.centerLeft,
            ),
        ],
      ),
    );
  }
}

/*
class _SpreadsheetBodyRow extends StatelessWidget {
  const _SpreadsheetBodyRow({
    required this.row,
    required this.absoluteRowIndex,
    required this.layout,
    required this.config,
    required this.dividerColor,
  });

  final List<String> row;
  final int absoluteRowIndex;
  final _SpreadsheetLayout layout;
  final AppSpreadsheetConfig config;
  final Color dividerColor;

  @override
  Widget build(BuildContext context) {
    final TextStyle textStyle =
        config.cellTextStyle ??
        Theme.of(context).textTheme.bodyMedium ??
        const TextStyle();

    final double? height = config.wrapCellText ? null : config.rowHeight;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (config.showRowNumbers)
          _SpreadsheetCell(
            width: config.rowNumberWidth,
            height: height,
            minHeight: config.rowHeight,
            value: '${absoluteRowIndex + 1}',
            padding: config.cellPadding,
            textStyle: textStyle,
            dividerColor: dividerColor,
            maxLines: 1,
            wrapText: false,
            alignment: Alignment.center,
          ),

        for (
          int columnIndex = 0;
          columnIndex < layout.columnCount;
          columnIndex++
        )
          _SpreadsheetCell(
            width: layout.columnWidth,
            height: height,
            minHeight: config.rowHeight,
            value: columnIndex < row.length ? row[columnIndex] : '',
            padding: config.cellPadding,
            textStyle: textStyle,
            dividerColor: dividerColor,
            maxLines: config.maxCellLines,
            wrapText: config.wrapCellText,
            alignment: Alignment.centerLeft,
          ),
      ],
    );
  }
}
*/

class _SpreadsheetCell extends StatelessWidget {
  const _SpreadsheetCell({
    required this.width,
    required this.value,
    required this.padding,
    required this.textStyle,
    required this.dividerColor,
    required this.maxLines,
    required this.wrapText,
    required this.alignment,
    this.height,
    this.minHeight,
  });

  final double width;
  final double? height;
  final double? minHeight;

  final String value;
  final EdgeInsets padding;
  final TextStyle textStyle;
  final Color dividerColor;
  final int? maxLines;
  final bool wrapText;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      constraints: minHeight == null
          ? null
          : BoxConstraints(minHeight: minHeight!),
      padding: padding,
      alignment: alignment,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: dividerColor),
          bottom: BorderSide(color: dividerColor),
        ),
      ),
      child: Text(
        value,
        maxLines: maxLines,
        softWrap: wrapText,
        overflow: maxLines == null
            ? TextOverflow.visible
            : TextOverflow.ellipsis,
        style: textStyle,
      ),
    );
  }
}

/*
class _SpreadsheetCell extends StatelessWidget {
  const _SpreadsheetCell({
    required this.width,
    required this.value,
    required this.padding,
    required this.textStyle,
    required this.dividerColor,
    required this.maxLines,
    required this.wrapText,
    required this.alignment,
    this.height,
    this.minHeight,
  });

  final double width;
  final double? height;
  final double? minHeight;

  final String value;
  final EdgeInsets padding;
  final TextStyle textStyle;
  final Color dividerColor;
  final int maxLines;
  final bool wrapText;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      constraints: BoxConstraints(minHeight: minHeight ?? 0),
      alignment: alignment,
      padding: padding,
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: dividerColor, width: 0.5),
          bottom: BorderSide(color: dividerColor, width: 0.5),
        ),
      ),
      child: Text(
        value,
        style: textStyle,
        maxLines: maxLines,
        softWrap: wrapText,
        overflow: wrapText ? TextOverflow.clip : TextOverflow.ellipsis,
      ),
    );
  }
}
*/

class _SheetSelector extends StatelessWidget {
  const _SheetSelector({
    required this.sheets,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<SpreadsheetSheet> sheets;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SizedBox(
        height: 48,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          scrollDirection: Axis.horizontal,
          itemCount: sheets.length,
          separatorBuilder: (BuildContext context, int index) =>
              const SizedBox(width: 6),
          itemBuilder: (BuildContext context, int index) {
            return ChoiceChip(
              label: Text(sheets[index].name),
              selected: index == selectedIndex,
              onSelected: (_) {
                onSelected(index);
              },
            );
          },
        ),
      ),
    );
  }
}

class _PaginationBar extends StatelessWidget {
  const _PaginationBar({
    required this.state,
    required this.config,
    required this.onRowsPerPageChanged,
    required this.onFirstPage,
    required this.onPreviousPage,
    required this.onNextPage,
    required this.onLastPage,
  });

  final SpreadsheetControllerState state;
  final AppSpreadsheetConfig config;

  final ValueChanged<int?> onRowsPerPageChanged;

  final VoidCallback onFirstPage;
  final VoidCallback onPreviousPage;
  final VoidCallback onNextPage;
  final VoidCallback onLastPage;

  @override
  Widget build(BuildContext context) {
    final List<int> options = _normalizedRowsPerPageOptions(
      config.rowsPerPageOptions,
      state.rowsPerPage,
    );

    final int firstRow = state.totalRows == 0
        ? 0
        : state.firstVisibleRowIndex + 1;

    final int lastRow = state.lastVisibleRowExclusive;

    final String itemRange = '$firstRow-$lastRow of ${state.totalRows}';

    final String pageText =
        '${state.safeCurrentPage + 1}'
        '/${state.totalPages}';

    final Color dividerColor =
        config.dividerColor ?? Theme.of(context).dividerColor;

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: dividerColor)),
        ),
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool compact = constraints.maxWidth < 600;

            if (compact) {
              return _buildCompactLayout(
                context: context,
                options: options,
                itemRange: itemRange,
                pageText: pageText,
              );
            }

            return _buildWideLayout(
              options: options,
              itemRange: itemRange,
              pageText: pageText,
            );
          },
        ),
      ),
    );
  }

  Widget _buildCompactLayout({
    required BuildContext context,
    required List<int> options,
    required String itemRange,
    required String pageText,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Top row:
          // rows selector + full item count
          Row(
            children: <Widget>[
              const Text('Rows:'),

              const SizedBox(width: 6),

              DropdownButton<int>(
                value: state.rowsPerPage,
                isDense: true,
                items: options
                    .map(
                      (int value) => DropdownMenuItem<int>(
                        value: value,
                        child: Text('$value'),
                      ),
                    )
                    .toList(growable: false),
                onChanged: onRowsPerPageChanged,
              ),

              const SizedBox(width: 12),

              Expanded(
                child: Text(
                  itemRange,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),

          const SizedBox(height: 4),

          // Bottom row:
          // all navigation remains visible
          Row(
            children: <Widget>[
              IconButton(
                tooltip: 'First page',
                visualDensity: VisualDensity.compact,
                onPressed: state.canGoPrevious ? onFirstPage : null,
                icon: const Icon(Icons.first_page),
              ),

              IconButton(
                tooltip: 'Previous page',
                visualDensity: VisualDensity.compact,
                onPressed: state.canGoPrevious ? onPreviousPage : null,
                icon: const Icon(Icons.chevron_left),
              ),

              Expanded(
                child: Text(
                  'Page $pageText',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),

              IconButton(
                tooltip: 'Next page',
                visualDensity: VisualDensity.compact,
                onPressed: state.canGoNext ? onNextPage : null,
                icon: const Icon(Icons.chevron_right),
              ),

              IconButton(
                tooltip: 'Last page',
                visualDensity: VisualDensity.compact,
                onPressed: state.canGoNext ? onLastPage : null,
                icon: const Icon(Icons.last_page),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWideLayout({
    required List<int> options,
    required String itemRange,
    required String pageText,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: <Widget>[
          const Text('Rows:'),

          const SizedBox(width: 8),

          DropdownButton<int>(
            value: state.rowsPerPage,
            isDense: true,
            items: options
                .map(
                  (int value) => DropdownMenuItem<int>(
                    value: value,
                    child: Text('$value'),
                  ),
                )
                .toList(growable: false),
            onChanged: onRowsPerPageChanged,
          ),

          const Spacer(),

          Flexible(
            child: Text(
              itemRange,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),

          IconButton(
            tooltip: 'First page',
            onPressed: state.canGoPrevious ? onFirstPage : null,
            icon: const Icon(Icons.first_page),
          ),

          IconButton(
            tooltip: 'Previous page',
            onPressed: state.canGoPrevious ? onPreviousPage : null,
            icon: const Icon(Icons.chevron_left),
          ),

          Text(pageText),

          IconButton(
            tooltip: 'Next page',
            onPressed: state.canGoNext ? onNextPage : null,
            icon: const Icon(Icons.chevron_right),
          ),

          IconButton(
            tooltip: 'Last page',
            onPressed: state.canGoNext ? onLastPage : null,
            icon: const Icon(Icons.last_page),
          ),
        ],
      ),
    );
  }

  static List<int> _normalizedRowsPerPageOptions(
    List<int> options,
    int currentValue,
  ) {
    final Set<int> values = <int>{
      ...options.where((int value) => value > 0),
      currentValue,
    };

    final List<int> result = values.toList()..sort();

    return result;
  }
}

/*
class _PaginationBar extends StatelessWidget {
  const _PaginationBar({
    required this.state,
    required this.config,
    required this.onRowsPerPageChanged,
    required this.onFirstPage,
    required this.onPreviousPage,
    required this.onNextPage,
    required this.onLastPage,
  });

  final SpreadsheetControllerState state;
  final AppSpreadsheetConfig config;

  final ValueChanged<int?> onRowsPerPageChanged;

  final VoidCallback onFirstPage;
  final VoidCallback onPreviousPage;
  final VoidCallback onNextPage;
  final VoidCallback onLastPage;

  @override
  Widget build(BuildContext context) {
    final List<int> options = _normalizedRowsPerPageOptions(
      config.rowsPerPageOptions,
      state.rowsPerPage,
    );

    final int firstRow = state.totalRows == 0
        ? 0
        : state.firstVisibleRowIndex + 1;

    final int lastRow = state.lastVisibleRowExclusive;

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: config.dividerColor ?? Theme.of(context).dividerColor,
            ),
          ),
        ),
        child: Row(
          children: <Widget>[
            const Text('Rows:'),

            const SizedBox(width: 8),

            DropdownButton<int>(
              value: state.rowsPerPage,
              isDense: true,
              items: options
                  .map(
                    (int value) => DropdownMenuItem<int>(
                      value: value,
                      child: Text('$value'),
                    ),
                  )
                  .toList(growable: false),
              onChanged: onRowsPerPageChanged,
            ),

            const Spacer(),

            Flexible(
              child: Text(
                '$firstRow-$lastRow '
                'of ${state.totalRows}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            IconButton(
              tooltip: 'First page',
              onPressed: state.canGoPrevious ? onFirstPage : null,
              icon: const Icon(Icons.first_page),
            ),

            IconButton(
              tooltip: 'Previous page',
              onPressed: state.canGoPrevious ? onPreviousPage : null,
              icon: const Icon(Icons.chevron_left),
            ),

            Text(
              '${state.safeCurrentPage + 1}'
              '/${state.totalPages}',
            ),

            IconButton(
              tooltip: 'Next page',
              onPressed: state.canGoNext ? onNextPage : null,
              icon: const Icon(Icons.chevron_right),
            ),

            IconButton(
              tooltip: 'Last page',
              onPressed: state.canGoNext ? onLastPage : null,
              icon: const Icon(Icons.last_page),
            ),
          ],
        ),
      ),
    );
  }

  static List<int> _normalizedRowsPerPageOptions(
    List<int> options,
    int currentValue,
  ) {
    final Set<int> values = <int>{
      ...options.where((int value) => value > 0),
      currentValue,
    };

    final List<int> result = values.toList()..sort();

    return result;
  }
}
*/

class _TruncatedDataBanner extends StatelessWidget {
  const _TruncatedDataBanner();

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: colorScheme.errorContainer,
      child: Row(
        children: <Widget>[
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Some spreadsheet data was '
              'limited by the configured '
              'row, column, or cell limits.',
              style: TextStyle(color: colorScheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpreadsheetLoadingView extends StatelessWidget {
  const _SpreadsheetLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator.adaptive(strokeWidth: 2),
      ),
    );
  }
}

class _SpreadsheetIdleView extends StatelessWidget {
  const _SpreadsheetIdleView();

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}

class _SpreadsheetEmptyView extends StatelessWidget {
  const _SpreadsheetEmptyView();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.table_rows_outlined, size: 44),
          SizedBox(height: 12),
          Text('No spreadsheet data found.'),
        ],
      ),
    );
  }
}

class _SpreadsheetErrorView extends StatelessWidget {
  const _SpreadsheetErrorView({required this.error, required this.onRetry});

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 44),
            const SizedBox(height: 12),
            Text(
              error?.toString() ?? 'Unable to load spreadsheet.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _VisibleSpreadsheetRow {
  const _VisibleSpreadsheetRow({
    required this.absoluteRowIndex,
    required this.values,
  });

  final int absoluteRowIndex;
  final List<String> values;
}

class _SpreadsheetLayout {
  const _SpreadsheetLayout({
    required this.columnCount,
    required this.columnWidth,
    required this.totalWidth,
  });

  final int columnCount;
  final double columnWidth;
  final double totalWidth;

  static _SpreadsheetLayout resolve({
    required SpreadsheetSheet sheet,
    required AppSpreadsheetConfig config,
  }) {
    final int columnCount = sheet.columnCount > 0 ? sheet.columnCount : 1;

    // Keep layout calculation O(1).
    //
    // We intentionally do not measure every cell.
    // Measuring large spreadsheets would create
    // unnecessary CPU work on the UI isolate.
    final double columnWidth = config.minColumnWidth.clamp(
      config.minColumnWidth,
      config.maxColumnWidth,
    );

    final double totalWidth =
        (columnCount * columnWidth) +
        (config.showRowNumbers ? config.rowNumberWidth : 0);

    return _SpreadsheetLayout(
      columnCount: columnCount,
      columnWidth: columnWidth,
      totalWidth: totalWidth,
    );
  }
}
