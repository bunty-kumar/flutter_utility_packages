// import 'dart:io';
// import 'dart:math' as math;
//
// import 'package:flutter/material.dart';
//
// import '../cache/native_pdf_memory_cache.dart';
// import '../controller/native_pdf_controller.dart';
// import '../models/native_pdf_document_info.dart';
// import '../models/native_pdf_source.dart';
// import '../platform/native_pdf_channel.dart';
// import '../service/native_pdf_network_service.dart';
// import 'native_pdf_page.dart';
//
// typedef NativePdfLoadedCallback = void Function(NativePdfDocumentInfo document);
//
// class NativePdfView extends StatefulWidget {
//   NativePdfView.file(
//     File file, {
//     super.key,
//     this.controller,
//     this.backgroundColor = const Color(0xFFF2F2F2),
//     this.pageSpacing = 12,
//     this.maxCachedPages = 8,
//     this.maxRenderWidth = 1800,
//     this.onDocumentLoaded,
//     this.onPageChanged,
//     this.onError,
//   }) : source = NativePdfFileSource(file);
//
//   NativePdfView.network(
//     String url, {
//     super.key,
//     Map<String, String> headers = const <String, String>{},
//     this.controller,
//     this.backgroundColor = const Color(0xFFF2F2F2),
//     this.pageSpacing = 12,
//     this.maxCachedPages = 8,
//     this.maxRenderWidth = 1800,
//     this.onDocumentLoaded,
//     this.onPageChanged,
//     this.onError,
//   }) : source = NativePdfNetworkSource(
//          url: url,
//          headers: Map<String, String>.unmodifiable(headers),
//        );
//
//   final NativePdfSource source;
//
//   final NativePdfController? controller;
//
//   final Color backgroundColor;
//   final double pageSpacing;
//   final int maxCachedPages;
//   final int maxRenderWidth;
//
//   final NativePdfLoadedCallback? onDocumentLoaded;
//
//   final ValueChanged<int>? onPageChanged;
//
//   final ValueChanged<Object>? onError;
//
//   @override
//   State<NativePdfView> createState() => _NativePdfViewState();
// }
//
// class _NativePdfViewState extends State<NativePdfView> {
//   final ScrollController _scrollController = ScrollController();
//
//   late NativePdfMemoryCache _memoryCache;
//
//   late Future<NativePdfDocumentInfo> _documentFuture;
//
//   NativePdfDocumentInfo? _document;
//
//   int _currentPage = 0;
//
//   double _estimatedPageExtent = 700;
//
//   @override
//   void initState() {
//     super.initState();
//
//     _memoryCache = NativePdfMemoryCache(maximumPages: widget.maxCachedPages);
//
//     _documentFuture = _open();
//   }
//
//   @override
//   void didUpdateWidget(covariant NativePdfView oldWidget) {
//     super.didUpdateWidget(oldWidget);
//
//     if (oldWidget.source != widget.source) {
//       _replaceDocument();
//     }
//
//     if (oldWidget.maxCachedPages != widget.maxCachedPages) {
//       _memoryCache.clear();
//
//       _memoryCache = NativePdfMemoryCache(maximumPages: widget.maxCachedPages);
//     }
//
//     if (oldWidget.controller != widget.controller) {
//       if (oldWidget.controller != null) {
//         NativePdfControllerBinding.detach(oldWidget.controller!);
//       }
//
//       _attachController();
//     }
//   }
//
//   Future<File> _resolveSource() async {
//     final NativePdfSource source = widget.source;
//
//     switch (source) {
//       case NativePdfFileSource():
//         return source.file;
//
//       case NativePdfNetworkSource():
//         return NativePdfNetworkService.download(
//           url: source.url,
//           headers: source.headers,
//         );
//     }
//   }
//
//   Future<NativePdfDocumentInfo> _open() async {
//     try {
//       final File file = await _resolveSource();
//
//       if (!await file.exists()) {
//         throw const FileSystemException('PDF file does not exist.');
//       }
//
//       if (await file.length() <= 4) {
//         throw const FormatException('PDF file is empty.');
//       }
//
//       final NativePdfDocumentInfo document =
//           await NativePdfChannel.openDocument(file.path);
//
//       _document = document;
//
//       if (mounted) {
//         _attachController();
//
//         widget.onDocumentLoaded?.call(document);
//       }
//
//       return document;
//     } catch (error) {
//       widget.onError?.call(error);
//       rethrow;
//     }
//   }
//
//   void _attachController() {
//     final NativePdfController? controller = widget.controller;
//
//     final NativePdfDocumentInfo? document = _document;
//
//     if (controller == null || document == null) {
//       return;
//     }
//
//     NativePdfControllerBinding.attach(
//       controller,
//       pageCount: document.pageCount,
//       goToPage: _goToPage,
//     );
//   }
//
//   Future<void> _goToPage(int pageIndex) async {
//     final NativePdfDocumentInfo? document = _document;
//
//     if (document == null ||
//         pageIndex < 0 ||
//         pageIndex >= document.pageCount ||
//         !_scrollController.hasClients) {
//       return;
//     }
//
//     final double offset = pageIndex * _estimatedPageExtent;
//
//     await _scrollController.animateTo(
//       offset.clamp(0, _scrollController.position.maxScrollExtent),
//       duration: const Duration(milliseconds: 280),
//       curve: Curves.easeOutCubic,
//     );
//   }
//
//   void _handleScroll() {
//     if (!_scrollController.hasClients || _document == null) {
//       return;
//     }
//
//     final int page = math.max(
//       0,
//       math.min(
//         _document!.pageCount - 1,
//         (_scrollController.offset / _estimatedPageExtent).round(),
//       ),
//     );
//
//     if (page == _currentPage) {
//       return;
//     }
//
//     _currentPage = page;
//
//     final NativePdfController? controller = widget.controller;
//
//     if (controller != null) {
//       NativePdfControllerBinding.setCurrentPage(controller, page);
//     }
//
//     widget.onPageChanged?.call(page);
//
//     if (mounted) {
//       setState(() {});
//     }
//   }
//
//   Future<void> _replaceDocument() async {
//     final NativePdfDocumentInfo? old = _document;
//
//     _document = null;
//     _currentPage = 0;
//
//     _memoryCache.clear();
//
//     if (widget.controller != null) {
//       NativePdfControllerBinding.detach(widget.controller!);
//     }
//
//     if (old != null) {
//       await NativePdfChannel.closeDocument(old.documentId);
//     }
//
//     if (!mounted) {
//       return;
//     }
//
//     setState(() {
//       _documentFuture = _open();
//     });
//   }
//
//   Future<void> _retry() async {
//     await _replaceDocument();
//   }
//
//   @override
//   void dispose() {
//     final NativePdfDocumentInfo? document = _document;
//
//     if (widget.controller != null) {
//       NativePdfControllerBinding.detach(widget.controller!);
//     }
//
//     _document = null;
//     _memoryCache.clear();
//
//     _scrollController.dispose();
//
//     if (document != null) {
//       NativePdfChannel.closeDocument(document.documentId);
//     }
//
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return ColoredBox(
//       color: widget.backgroundColor,
//       child: FutureBuilder<NativePdfDocumentInfo>(
//         future: _documentFuture,
//         builder:
//             (
//               BuildContext context,
//               AsyncSnapshot<NativePdfDocumentInfo> snapshot,
//             ) {
//               if (snapshot.connectionState != ConnectionState.done) {
//                 return const Center(
//                   child: CircularProgressIndicator.adaptive(),
//                 );
//               }
//
//               if (snapshot.hasError) {
//                 return _DocumentErrorView(
//                   error: snapshot.error,
//                   onRetry: _retry,
//                 );
//               }
//
//               final NativePdfDocumentInfo? document = snapshot.data;
//
//               if (document == null) {
//                 return _DocumentErrorView(
//                   error: const FormatException('Unable to open PDF.'),
//                   onRetry: _retry,
//                 );
//               }
//
//               return LayoutBuilder(
//                 builder: (BuildContext context, BoxConstraints constraints) {
//                   final double pixelRatio = MediaQuery.devicePixelRatioOf(
//                     context,
//                   );
//
//                   final int targetWidth = math.min(
//                     widget.maxRenderWidth,
//                     math.max(320, (constraints.maxWidth * pixelRatio).round()),
//                   );
//
//                   _estimatedPageExtent =
//                       constraints.maxWidth * 1.42 + widget.pageSpacing;
//
//                   return Stack(
//                     children: <Widget>[
//                       Positioned.fill(
//                         child: NotificationListener<ScrollNotification>(
//                           onNotification: (ScrollNotification notification) {
//                             _handleScroll();
//                             return false;
//                           },
//                           child: ListView.builder(
//                             controller: _scrollController,
//                             padding: EdgeInsets.symmetric(
//                               vertical: widget.pageSpacing,
//                             ),
//                             cacheExtent: constraints.maxHeight * 1.5,
//                             itemCount: document.pageCount,
//                             itemBuilder: (BuildContext context, int index) {
//                               return NativePdfPage(
//                                 key: ValueKey<String>(
//                                   '${document.documentId}:'
//                                   '$index:$targetWidth',
//                                 ),
//                                 documentId: document.documentId,
//                                 pageIndex: index,
//                                 targetWidth: targetWidth,
//                                 spacing: widget.pageSpacing,
//                                 cacheRead: _memoryCache.get,
//                                 cacheWrite: _memoryCache.put,
//                               );
//                             },
//                           ),
//                         ),
//                       ),
//                       Positioned(
//                         top: 12,
//                         right: 12,
//                         child: SafeArea(
//                           child: _PageIndicator(
//                             currentPage: _currentPage + 1,
//                             totalPages: document.pageCount,
//                           ),
//                         ),
//                       ),
//                     ],
//                   );
//                 },
//               );
//             },
//       ),
//     );
//   }
// }
//
// class _PageIndicator extends StatelessWidget {
//   const _PageIndicator({required this.currentPage, required this.totalPages});
//
//   final int currentPage;
//   final int totalPages;
//
//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: Colors.black.withValues(alpha: 0.72),
//       borderRadius: BorderRadius.circular(20),
//       child: Padding(
//         padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
//         child: Text(
//           '$currentPage / $totalPages',
//           style: const TextStyle(
//             color: Colors.white,
//             fontWeight: FontWeight.w600,
//           ),
//         ),
//       ),
//     );
//   }
// }
//
// class _DocumentErrorView extends StatelessWidget {
//   const _DocumentErrorView({required this.error, required this.onRetry});
//
//   final Object? error;
//   final VoidCallback onRetry;
//
//   @override
//   Widget build(BuildContext context) {
//     return Center(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(24),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           children: <Widget>[
//             Icon(
//               Icons.picture_as_pdf_outlined,
//               size: 52,
//               color: Theme.of(context).colorScheme.error,
//             ),
//             const SizedBox(height: 16),
//             Text(
//               'Unable to open PDF',
//               style: Theme.of(context).textTheme.titleMedium,
//             ),
//             const SizedBox(height: 8),
//             Text('$error', textAlign: TextAlign.center),
//             const SizedBox(height: 16),
//             FilledButton.icon(
//               onPressed: onRetry,
//               icon: const Icon(Icons.refresh),
//               label: const Text('Retry'),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../cache/native_pdf_memory_cache.dart';
import '../controller/native_pdf_controller.dart';
import '../models/native_pdf_builders.dart';
import '../models/native_pdf_document_info.dart';
import '../models/native_pdf_indicator_position.dart';
import '../models/native_pdf_layout_metrics.dart';
import '../models/native_pdf_page_size.dart';
import '../models/native_pdf_source.dart';
import '../models/native_pdf_view_config.dart';
import '../models/native_pdf_view_state.dart';
import '../platform/native_pdf_channel.dart';
import '../service/native_pdf_layout_service.dart';
import '../service/native_pdf_memory_service.dart';
import '../service/native_pdf_network_service.dart';
import '../state/native_pdf_state_controller.dart';
import 'native_pdf_page.dart';

class NativePdfView extends StatefulWidget {
  const NativePdfView({
    super.key,
    required this.source,
    this.controller,
    this.config = const NativePdfViewConfig(),
    this.loadingBuilder,
    this.errorBuilder,
    this.pageLoadingBuilder,
    this.pageErrorBuilder,
    this.pageIndicatorBuilder,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onScaleChanged,
    this.onError,
  });

  NativePdfView.file(
    File file, {
    super.key,
    this.controller,
    this.config = const NativePdfViewConfig(),
    this.loadingBuilder,
    this.errorBuilder,
    this.pageLoadingBuilder,
    this.pageErrorBuilder,
    this.pageIndicatorBuilder,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onScaleChanged,
    this.onError,
  }) : source = NativePdfFileSource(file);

  NativePdfView.path(
    String path, {
    super.key,
    this.controller,
    this.config = const NativePdfViewConfig(),
    this.loadingBuilder,
    this.errorBuilder,
    this.pageLoadingBuilder,
    this.pageErrorBuilder,
    this.pageIndicatorBuilder,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onScaleChanged,
    this.onError,
  }) : source = NativePdfPathSource(path);

  NativePdfView.network(
    String url, {
    super.key,
    Map<String, String> headers = const <String, String>{},
    this.controller,
    this.config = const NativePdfViewConfig(),
    this.loadingBuilder,
    this.errorBuilder,
    this.pageLoadingBuilder,
    this.pageErrorBuilder,
    this.pageIndicatorBuilder,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onScaleChanged,
    this.onError,
  }) : source = NativePdfNetworkSource(url: url, headers: headers);

  NativePdfView.memory(
    Uint8List bytes, {
    super.key,
    String? cacheKey,
    this.controller,
    this.config = const NativePdfViewConfig(),
    this.loadingBuilder,
    this.errorBuilder,
    this.pageLoadingBuilder,
    this.pageErrorBuilder,
    this.pageIndicatorBuilder,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onScaleChanged,
    this.onError,
  }) : source = NativePdfMemorySource(bytes: bytes, cacheKey: cacheKey);

  final NativePdfSource source;

  final NativePdfController? controller;

  final NativePdfViewConfig config;

  final NativePdfLoadingBuilder? loadingBuilder;

  final NativePdfErrorBuilder? errorBuilder;

  final NativePdfPageLoadingBuilder? pageLoadingBuilder;

  final NativePdfPageErrorBuilder? pageErrorBuilder;

  final NativePdfPageIndicatorBuilder? pageIndicatorBuilder;

  final ValueChanged<NativePdfDocumentInfo>? onDocumentLoaded;

  final ValueChanged<int>? onPageChanged;

  final ValueChanged<double>? onScaleChanged;

  final ValueChanged<Object>? onError;

  @override
  State<NativePdfView> createState() => _NativePdfViewState();
}

class _NativePdfViewState extends State<NativePdfView>
    with SingleTickerProviderStateMixin {
  static const Duration _zoomDuration = Duration(milliseconds: 250);

  static const Duration _doubleTapTimeout = Duration(milliseconds: 300);

  static const double _doubleTapDistance = 44.0;

  static const double _tapMoveTolerance = 18.0;

  static const double _scaleTolerance = 0.02;

  final ScrollController _scrollController = ScrollController();

  late final TransformationController _transformationController;

  late final AnimationController _zoomAnimationController;

  late final NativePdfStateController _stateController;

  late final ValueNotifier<NativePdfLayoutMetrics> _layoutNotifier;

  late NativePdfMemoryCache _memoryCache;

  Animation<Matrix4>? _zoomAnimation;

  NativePdfDocumentInfo? _document;

  List<NativePdfPageSize> _pageSizes = const <NativePdfPageSize>[];

  double _lastLayoutWidth = 0.0;

  double _lastReportedScale = 1.0;

  DateTime? _lastTapTime;

  Offset? _lastTapPosition;

  Offset? _pointerDownPosition;

  final Set<int> _activePointers = <int>{};

  bool _pointerMoved = false;

  bool _multiTouchGesture = false;

  bool _initialPageApplied = false;

  int _documentGeneration = 0;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    _transformationController = TransformationController();

    _zoomAnimationController = AnimationController(
      vsync: this,
      duration: _zoomDuration,
    );

    _stateController = NativePdfStateController();

    _layoutNotifier = ValueNotifier<NativePdfLayoutMetrics>(
      NativePdfLayoutMetrics.empty(),
    );

    _memoryCache = NativePdfMemoryCache(
      maximumPages: widget.config.maxCachedPages,
    );

    _startOpeningDocument();
  }

  @override
  void didUpdateWidget(covariant NativePdfView oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.source != widget.source) {
      unawaited(_replaceDocument());
      return;
    }

    if (oldWidget.controller != widget.controller) {
      final NativePdfController? oldController = oldWidget.controller;

      if (oldController != null) {
        NativePdfControllerBinding.detach(oldController);
      }

      _attachController();
    }

    if (oldWidget.config.maxCachedPages != widget.config.maxCachedPages) {
      _memoryCache.clear();

      _memoryCache = NativePdfMemoryCache(
        maximumPages: widget.config.maxCachedPages,
      );
    }

    if (oldWidget.config.pageSpacing != widget.config.pageSpacing ||
        oldWidget.config.horizontalPagePadding !=
            widget.config.horizontalPagePadding) {
      _invalidateLayout();
    }

    if (oldWidget.config.initialPage != widget.config.initialPage) {
      _initialPageApplied = false;
      _scheduleInitialPage();
    }

    if (oldWidget.config.minScale != widget.config.minScale ||
        oldWidget.config.maxScale != widget.config.maxScale) {
      _clampCurrentScaleToConfig();
    }
  }

  void _startOpeningDocument() {
    final int generation = ++_documentGeneration;

    _stateController.setLoading();

    unawaited(_openDocument(generation: generation));
  }

  Future<File> _resolveSource() async {
    final NativePdfSource source = widget.source;

    switch (source) {
      case NativePdfFileSource():
        return source.file;

      case NativePdfPathSource():
        return File(source.path);

      case NativePdfNetworkSource():
        return NativePdfNetworkService.download(
          url: source.url,
          headers: source.headers,
        );

      case NativePdfMemorySource():
        return NativePdfMemoryService.resolve(
          bytes: source.bytes,
          cacheKey: source.cacheKey,
        );
    }
  }

  Future<void> _openDocument({required int generation}) async {
    NativePdfDocumentInfo? openedDocument;

    try {
      final File file = await _resolveSource();

      if (!_isGenerationCurrent(generation)) {
        return;
      }

      if (!await file.exists()) {
        throw const FileSystemException('PDF file does not exist.');
      }

      final int fileLength = await file.length();

      if (fileLength <= 4) {
        throw const FormatException('PDF file is empty.');
      }

      openedDocument = await NativePdfChannel.openDocument(file.path);

      if (!_isGenerationCurrent(generation)) {
        await _safeCloseDocument(openedDocument.documentId);
        return;
      }

      final List<NativePdfPageSize> pageSizes =
          await NativePdfLayoutService.loadPageSizes(
            documentId: openedDocument.documentId,
            pageCount: openedDocument.pageCount,
          );

      if (!_isGenerationCurrent(generation)) {
        await _safeCloseDocument(openedDocument.documentId);
        return;
      }

      _document = openedDocument;

      _pageSizes = List<NativePdfPageSize>.unmodifiable(pageSizes);

      _lastLayoutWidth = 0.0;

      _initialPageApplied = false;

      _stateController.setDocument(openedDocument);

      _attachController();

      widget.onDocumentLoaded?.call(openedDocument);

      _scheduleInitialPage();
    } catch (error) {
      if (openedDocument != null &&
          _document?.documentId != openedDocument.documentId) {
        await _safeCloseDocument(openedDocument.documentId);
      }

      if (!_isGenerationCurrent(generation)) {
        return;
      }

      _stateController.setError(error);

      widget.onError?.call(error);
    }
  }

  bool _isGenerationCurrent(int generation) {
    return !_disposed && mounted && generation == _documentGeneration;
  }

  Future<void> _safeCloseDocument(String documentId) async {
    try {
      await NativePdfChannel.closeDocument(documentId);
    } catch (_) {
      // Closing should never crash the viewer lifecycle.
    }
  }

  void _attachController() {
    final NativePdfController? controller = widget.controller;

    final NativePdfDocumentInfo? document = _document;

    if (controller == null || document == null) {
      return;
    }

    NativePdfControllerBinding.attach(
      controller,
      pageCount: document.pageCount,
      goToPage: _goToPage,
      zoomIn: _zoomIn,
      zoomOut: _zoomOut,
      resetZoom: _resetZoomAnimated,
    );

    NativePdfControllerBinding.setCurrentPage(
      controller,
      _stateController.value.currentPage,
    );

    NativePdfControllerBinding.setCurrentScale(
      controller,
      _transformationController.value.getMaxScaleOnAxis(),
    );
  }

  void _invalidateLayout() {
    _lastLayoutWidth = 0.0;

    _layoutNotifier.value = NativePdfLayoutMetrics.empty();

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && mounted) {
          _scheduleInitialPage();
        }
      });
    }
  }

  void _updateLayoutMetrics(double viewportWidth) {
    if (_pageSizes.isEmpty || viewportWidth <= 0) {
      return;
    }

    if ((_lastLayoutWidth - viewportWidth).abs() < 0.5 &&
        !_layoutNotifier.value.isEmpty) {
      return;
    }

    _lastLayoutWidth = viewportWidth;

    final NativePdfLayoutMetrics metrics = NativePdfLayoutMetrics.calculate(
      pageSizes: _pageSizes,
      viewportWidth: viewportWidth,
      horizontalPadding: widget.config.horizontalPagePadding * 2,
      pageSpacing: widget.config.pageSpacing,
      verticalPadding: widget.config.pageSpacing,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed || !mounted) {
        return;
      }

      if ((_lastLayoutWidth - viewportWidth).abs() >= 0.5) {
        return;
      }

      _layoutNotifier.value = metrics;

      _scheduleInitialPage();
    });
  }

  void _scheduleInitialPage() {
    if (_initialPageApplied) {
      return;
    }

    final NativePdfDocumentInfo? document = _document;

    if (document == null) {
      return;
    }

    if (_layoutNotifier.value.isEmpty) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_disposed ||
          !mounted ||
          _initialPageApplied ||
          !_scrollController.hasClients) {
        return;
      }

      final int targetPage = widget.config.initialPage.clamp(
        0,
        math.max(0, document.pageCount - 1),
      );

      _initialPageApplied = true;

      unawaited(_jumpToPage(targetPage));
    });
  }

  Future<void> _jumpToPage(int pageIndex) async {
    final NativePdfLayoutMetrics metrics = _layoutNotifier.value;

    if (metrics.isEmpty || !_scrollController.hasClients) {
      return;
    }

    final double targetOffset = metrics.offsetForPage(pageIndex);

    final double safeOffset = targetOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    _scrollController.jumpTo(safeOffset);

    _updateCurrentPageFromScroll();
  }

  Future<void> _goToPage(int pageIndex) async {
    final NativePdfDocumentInfo? document = _document;

    if (document == null ||
        pageIndex < 0 ||
        pageIndex >= document.pageCount ||
        !_scrollController.hasClients) {
      return;
    }

    final NativePdfLayoutMetrics metrics = _layoutNotifier.value;

    if (metrics.isEmpty) {
      return;
    }

    final double targetOffset = metrics.offsetForPage(pageIndex);

    final double safeOffset = targetOffset.clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );

    await _scrollController.animateTo(
      safeOffset,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );

    _setCurrentPage(pageIndex);
  }

  void _updateCurrentPageFromScroll() {
    if (!_scrollController.hasClients || _document == null) {
      return;
    }

    final NativePdfLayoutMetrics metrics = _layoutNotifier.value;

    if (metrics.isEmpty) {
      return;
    }

    final double viewportCenter =
        _scrollController.offset +
        (_scrollController.position.viewportDimension / 2);

    final int page = metrics.pageForOffset(viewportCenter);

    _setCurrentPage(page);
  }

  void _setCurrentPage(int pageIndex) {
    final NativePdfDocumentInfo? document = _document;

    if (document == null || document.pageCount <= 0) {
      return;
    }

    final int safePage = pageIndex.clamp(0, document.pageCount - 1);

    if (_stateController.value.currentPage == safePage) {
      return;
    }

    _stateController.setCurrentPage(safePage);

    final NativePdfController? controller = widget.controller;

    if (controller != null) {
      NativePdfControllerBinding.setCurrentPage(controller, safePage);
    }

    widget.onPageChanged?.call(safePage);
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);

    if (_activePointers.length == 1) {
      _pointerDownPosition = event.localPosition;

      _pointerMoved = false;

      _multiTouchGesture = false;
    } else {
      _multiTouchGesture = true;

      _lastTapTime = null;

      _lastTapPosition = null;
    }
  }

  void _handlePointerMove(PointerMoveEvent event) {
    final Offset? start = _pointerDownPosition;

    if (start == null) {
      return;
    }

    if ((event.localPosition - start).distance > _tapMoveTolerance) {
      _pointerMoved = true;
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final bool isTapCandidate =
        _activePointers.length == 1 && !_multiTouchGesture && !_pointerMoved;

    _activePointers.remove(event.pointer);

    if (isTapCandidate) {
      _registerTap(event.localPosition);
    }

    if (_activePointers.isEmpty) {
      _pointerDownPosition = null;

      _pointerMoved = false;

      _multiTouchGesture = false;
    }
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _activePointers.remove(event.pointer);

    if (_activePointers.isEmpty) {
      _pointerDownPosition = null;

      _pointerMoved = false;

      _multiTouchGesture = false;
    }
  }

  void _registerTap(Offset position) {
    if (!widget.config.enableDoubleTapZoom) {
      return;
    }

    final DateTime now = DateTime.now();

    final DateTime? previousTime = _lastTapTime;

    final Offset? previousPosition = _lastTapPosition;

    final bool withinTime =
        previousTime != null &&
        now.difference(previousTime) <= _doubleTapTimeout;

    final bool withinDistance =
        previousPosition != null &&
        (position - previousPosition).distance <= _doubleTapDistance;

    if (withinTime && withinDistance) {
      _lastTapTime = null;

      _lastTapPosition = null;

      unawaited(_toggleDoubleTapZoom(position));

      return;
    }

    _lastTapTime = now;

    _lastTapPosition = position;
  }

  Future<void> _toggleDoubleTapZoom(Offset position) async {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    if (currentScale > widget.config.minScale + _scaleTolerance) {
      await _animateTransform(Matrix4.identity());

      return;
    }

    final double targetScale = widget.config.doubleTapScale.clamp(
      widget.config.minScale,
      widget.config.maxScale,
    );

    await _animateTransform(
      _zoomMatrixAt(position: position, scale: targetScale),
    );
  }

  Matrix4 _zoomMatrixAt({required Offset position, required double scale}) {
    return Matrix4.identity()
      ..translate(-position.dx * (scale - 1), -position.dy * (scale - 1))
      ..scale(scale);
  }

  Future<void> _zoomIn() async {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    final double targetScale = (currentScale * 1.5).clamp(
      widget.config.minScale,
      widget.config.maxScale,
    );

    await _animateScaleTo(targetScale);
  }

  Future<void> _zoomOut() async {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    final double targetScale = (currentScale / 1.5).clamp(
      widget.config.minScale,
      widget.config.maxScale,
    );

    if (targetScale <= widget.config.minScale + _scaleTolerance) {
      await _resetZoomAnimated();
      return;
    }

    await _animateScaleTo(targetScale);
  }

  Future<void> _resetZoomAnimated() async {
    await _animateTransform(Matrix4.identity());
  }

  Future<void> _animateScaleTo(double targetScale) async {
    if (!mounted) {
      return;
    }

    final RenderObject? renderObject = context.findRenderObject();

    if (renderObject is! RenderBox || !renderObject.hasSize) {
      return;
    }

    final Size size = renderObject.size;

    if (size.isEmpty) {
      return;
    }

    final Offset center = Offset(size.width / 2, size.height / 2);

    await _animateTransform(
      _zoomMatrixAt(position: center, scale: targetScale),
    );
  }

  Future<void> _animateTransform(Matrix4 target) async {
    _stopZoomAnimation();

    final Matrix4 begin = Matrix4.copy(_transformationController.value);

    final Animation<Matrix4> animation = Matrix4Tween(begin: begin, end: target)
        .animate(
          CurvedAnimation(
            parent: _zoomAnimationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _zoomAnimation = animation;

    animation.addListener(_handleZoomAnimationTick);

    try {
      await _zoomAnimationController.forward(from: 0.0).orCancel;
    } on TickerCanceled {
      // A user gesture or newer animation replaced this animation.
    } finally {
      if (_zoomAnimation == animation) {
        animation.removeListener(_handleZoomAnimationTick);

        _zoomAnimation = null;
      }
    }
  }

  void _handleZoomAnimationTick() {
    final Animation<Matrix4>? animation = _zoomAnimation;

    if (animation == null) {
      return;
    }

    _transformationController.value = animation.value;

    _reportScaleIfChanged();
  }

  void _stopZoomAnimation() {
    if (_zoomAnimationController.isAnimating) {
      _zoomAnimationController.stop();
    }

    final Animation<Matrix4>? animation = _zoomAnimation;

    if (animation != null) {
      animation.removeListener(_handleZoomAnimationTick);
    }

    _zoomAnimation = null;
  }

  void _handleInteractionStart(ScaleStartDetails details) {
    _stopZoomAnimation();
  }

  void _handleInteractionUpdate(ScaleUpdateDetails details) {
    _reportScaleIfChanged();
  }

  void _handleInteractionEnd(ScaleEndDetails details) {
    _reportScaleIfChanged();
  }

  void _reportScaleIfChanged() {
    final double scale = _transformationController.value.getMaxScaleOnAxis();

    if ((scale - _lastReportedScale).abs() < 0.01) {
      return;
    }

    _lastReportedScale = scale;

    final bool isZoomed = scale > widget.config.minScale + _scaleTolerance;

    _stateController.setZoomed(isZoomed);

    final NativePdfController? controller = widget.controller;

    if (controller != null) {
      NativePdfControllerBinding.setCurrentScale(controller, scale);
    }

    widget.onScaleChanged?.call(scale);
  }

  void _clampCurrentScaleToConfig() {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    final double targetScale = currentScale.clamp(
      widget.config.minScale,
      widget.config.maxScale,
    );

    if ((targetScale - currentScale).abs() < 0.01) {
      return;
    }

    unawaited(_animateScaleTo(targetScale));
  }

  void _resetInteractionState() {
    _stopZoomAnimation();

    _transformationController.value = Matrix4.identity();

    _lastReportedScale = widget.config.minScale;

    _activePointers.clear();

    _lastTapTime = null;

    _lastTapPosition = null;

    _pointerDownPosition = null;

    _pointerMoved = false;

    _multiTouchGesture = false;

    _stateController.setZoomed(false);

    final NativePdfController? controller = widget.controller;

    if (controller != null) {
      NativePdfControllerBinding.setCurrentScale(
        controller,
        widget.config.minScale,
      );
    }
  }

  Future<void> _replaceDocument() async {
    final int generation = ++_documentGeneration;

    final NativePdfDocumentInfo? oldDocument = _document;

    _document = null;

    _pageSizes = const <NativePdfPageSize>[];

    _lastLayoutWidth = 0.0;

    _initialPageApplied = false;

    _layoutNotifier.value = NativePdfLayoutMetrics.empty();

    _memoryCache.clear();

    _resetInteractionState();

    final NativePdfController? controller = widget.controller;

    if (controller != null) {
      NativePdfControllerBinding.detach(controller);
    }

    _stateController.setLoading();

    if (oldDocument != null) {
      await _safeCloseDocument(oldDocument.documentId);
    }

    if (!_isGenerationCurrent(generation)) {
      return;
    }

    await _openDocument(generation: generation);
  }

  Future<void> _retry() async {
    await _replaceDocument();
  }

  Alignment _indicatorAlignment() {
    return switch (widget.config.indicatorPosition) {
      NativePdfIndicatorPosition.topLeft => Alignment.topLeft,
      NativePdfIndicatorPosition.topCenter => Alignment.topCenter,
      NativePdfIndicatorPosition.topRight => Alignment.topRight,
      NativePdfIndicatorPosition.bottomLeft => Alignment.bottomLeft,
      NativePdfIndicatorPosition.bottomCenter => Alignment.bottomCenter,
      NativePdfIndicatorPosition.bottomRight => Alignment.bottomRight,
    };
  }

  Widget _buildLoading(BuildContext context) {
    final NativePdfLoadingBuilder? builder = widget.loadingBuilder;

    if (builder != null) {
      return builder(context);
    }

    return const Center(
      child: SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator.adaptive(strokeWidth: 2),
      ),
    );
  }

  Widget _buildError(BuildContext context, Object error) {
    final NativePdfErrorBuilder? builder = widget.errorBuilder;

    if (builder != null) {
      return builder(context, error, _retry);
    }

    return _DocumentErrorView(error: error, onRetry: _retry);
  }

  Widget _buildPageIndicator(BuildContext context, NativePdfViewState state) {
    final int totalPages = state.pageCount;

    if (totalPages <= 0) {
      return const SizedBox.shrink();
    }

    final int currentPage = state.currentPage + 1;

    final NativePdfPageIndicatorBuilder? builder = widget.pageIndicatorBuilder;

    if (builder != null) {
      return builder(context, currentPage, totalPages);
    }

    return _PageIndicator(currentPage: currentPage, totalPages: totalPages);
  }

  Widget _buildDocument(BuildContext context, NativePdfDocumentInfo document) {
    if (_pageSizes.length != document.pageCount) {
      return _buildError(
        context,
        StateError(
          'Invalid PDF page metadata. '
          'Expected ${document.pageCount} pages, '
          'received ${_pageSizes.length}.',
        ),
      );
    }
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double viewportWidth = constraints.maxWidth;

        final double pixelRatio = MediaQuery.devicePixelRatioOf(context);

        final int targetWidth = math.min(
          widget.config.maxRenderWidth,
          math.max(320, (viewportWidth * pixelRatio).round()),
        );

        _updateLayoutMetrics(viewportWidth);

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _handlePointerDown,
                onPointerMove: _handlePointerMove,
                onPointerUp: _handlePointerUp,
                onPointerCancel: _handlePointerCancel,
                child: InteractiveViewer(
                  transformationController: _transformationController,
                  minScale: widget.config.minScale,
                  maxScale: widget.config.maxScale,
                  panEnabled: true,
                  scaleEnabled: widget.config.enablePinchZoom,
                  panAxis: PanAxis.free,
                  clipBehavior: Clip.hardEdge,
                  boundaryMargin: EdgeInsets.zero,
                  onInteractionStart: _handleInteractionStart,
                  onInteractionUpdate: _handleInteractionUpdate,
                  onInteractionEnd: _handleInteractionEnd,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    height: constraints.maxHeight,
                    child: NotificationListener<ScrollNotification>(
                      onNotification: (ScrollNotification notification) {
                        _updateCurrentPageFromScroll();

                        return false;
                      },
                      child: ListView.builder(
                        controller: _scrollController,
                        physics: widget.config.scrollPhysics,
                        padding: EdgeInsets.symmetric(
                          vertical: widget.config.pageSpacing,
                        ),
                        cacheExtent:
                            constraints.maxHeight *
                            widget.config.cacheExtentMultiplier,
                        itemCount: document.pageCount,
                        itemBuilder: (BuildContext context, int index) {
                          return NativePdfPage(
                            key: ValueKey<String>(
                              '${document.documentId}:'
                              '$index:'
                              '$targetWidth',
                            ),
                            documentId: document.documentId,
                            pageIndex: index,

                            // Important:
                            // already loaded once at document level.
                            pageSize: _pageSizes[index],

                            targetWidth: targetWidth,

                            spacing: widget.config.pageSpacing,

                            horizontalPadding:
                                widget.config.horizontalPagePadding,

                            cacheRead: _memoryCache.get,

                            cacheWrite: _memoryCache.put,

                            loadingBuilder: widget.pageLoadingBuilder,

                            errorBuilder: widget.pageErrorBuilder,
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (widget.config.showPageIndicator)
              Positioned.fill(
                child: IgnorePointer(
                  child: SafeArea(
                    child: Align(
                      alignment: _indicatorAlignment(),
                      child: Padding(
                        padding: widget.config.indicatorMargin,
                        child: ValueListenableBuilder<NativePdfViewState>(
                          valueListenable: _stateController,
                          builder:
                              (
                                BuildContext context,
                                NativePdfViewState state,
                                Widget? child,
                              ) {
                                return _buildPageIndicator(context, state);
                              },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.config.backgroundColor,
      child: ValueListenableBuilder<NativePdfViewState>(
        valueListenable: _stateController,
        builder:
            (BuildContext context, NativePdfViewState state, Widget? child) {
              if (state.isLoading) {
                return _buildLoading(context);
              }

              final Object? error = state.error;

              if (error != null) {
                return _buildError(context, error);
              }

              final NativePdfDocumentInfo? document = state.document;

              if (document == null) {
                return _buildError(
                  context,
                  const FormatException('Unable to open PDF.'),
                );
              }

              return _buildDocument(context, document);
            },
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;

    _documentGeneration++;

    final NativePdfDocumentInfo? document = _document;

    _document = null;

    final NativePdfController? controller = widget.controller;

    if (controller != null) {
      NativePdfControllerBinding.detach(controller);
    }

    _memoryCache.clear();

    _stopZoomAnimation();

    _zoomAnimationController.dispose();

    _transformationController.dispose();

    _scrollController.dispose();

    _layoutNotifier.dispose();

    _stateController.dispose();

    if (document != null) {
      unawaited(_safeCloseDocument(document.documentId));
    }

    super.dispose();
  }
}

class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.currentPage, required this.totalPages});

  final int currentPage;

  final int totalPages;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          '$currentPage / $totalPages',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _DocumentErrorView extends StatelessWidget {
  const _DocumentErrorView({required this.error, required this.onRetry});

  final Object error;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.picture_as_pdf_outlined,
              size: 52,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to open PDF',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text('$error', textAlign: TextAlign.center),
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
