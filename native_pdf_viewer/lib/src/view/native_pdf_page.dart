// import 'dart:typed_data';
//
// import 'package:flutter/material.dart';
//
// import '../models/native_pdf_page_size.dart';
// import '../platform/native_pdf_channel.dart';
//
// class NativePdfPage extends StatefulWidget {
//   const NativePdfPage({
//     super.key,
//     required this.documentId,
//     required this.pageIndex,
//     required this.targetWidth,
//     required this.spacing,
//     required this.cacheRead,
//     required this.cacheWrite,
//   });
//
//   final String documentId;
//   final int pageIndex;
//   final int targetWidth;
//   final double spacing;
//
//   final Uint8List? Function(String key) cacheRead;
//
//   final void Function(String key, Uint8List bytes) cacheWrite;
//
//   @override
//   State<NativePdfPage> createState() => _NativePdfPageState();
// }
//
// class _NativePdfPageState extends State<NativePdfPage> {
//   late Future<_PagePayload> _future;
//
//   @override
//   void initState() {
//     super.initState();
//     _future = _load();
//   }
//
//   @override
//   void didUpdateWidget(covariant NativePdfPage oldWidget) {
//     super.didUpdateWidget(oldWidget);
//
//     if (oldWidget.documentId != widget.documentId ||
//         oldWidget.pageIndex != widget.pageIndex ||
//         oldWidget.targetWidth != widget.targetWidth) {
//       _future = _load();
//     }
//   }
//
//   String get _cacheKey {
//     return '${widget.documentId}:'
//         '${widget.pageIndex}:'
//         '${widget.targetWidth}';
//   }
//
//   Future<_PagePayload> _load() async {
//     final NativePdfPageSize size = await NativePdfChannel.getPageSize(
//       documentId: widget.documentId,
//       pageIndex: widget.pageIndex,
//     );
//
//     Uint8List? bytes = widget.cacheRead(_cacheKey);
//
//     if (bytes == null) {
//       bytes = await NativePdfChannel.renderPage(
//         documentId: widget.documentId,
//         pageIndex: widget.pageIndex,
//         targetWidth: widget.targetWidth,
//       );
//
//       widget.cacheWrite(_cacheKey, bytes);
//     }
//
//     return _PagePayload(size: size, bytes: bytes);
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: EdgeInsets.only(left: 8, right: 8, bottom: widget.spacing),
//       child: FutureBuilder<_PagePayload>(
//         future: _future,
//         builder: (BuildContext context, AsyncSnapshot<_PagePayload> snapshot) {
//           if (snapshot.hasError) {
//             return _PageErrorView(
//               pageNumber: widget.pageIndex + 1,
//               onRetry: () {
//                 setState(() {
//                   _future = _load();
//                 });
//               },
//             );
//           }
//
//           if (!snapshot.hasData) {
//             return const _PageLoadingView();
//           }
//
//           final _PagePayload payload = snapshot.requireData;
//
//           return AspectRatio(
//             aspectRatio: payload.size.aspectRatio,
//             child: Material(
//               color: Colors.white,
//               elevation: 1,
//               clipBehavior: Clip.hardEdge,
//               child: InteractiveViewer(
//                 minScale: 1,
//                 maxScale: 4,
//                 panEnabled: true,
//                 scaleEnabled: true,
//                 child: SizedBox.expand(
//                   child: Image.memory(
//                     payload.bytes,
//                     fit: BoxFit.contain,
//                     gaplessPlayback: true,
//                     filterQuality: FilterQuality.medium,
//                   ),
//                 ),
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }
// }
//
// class _PagePayload {
//   const _PagePayload({required this.size, required this.bytes});
//
//   final NativePdfPageSize size;
//   final Uint8List bytes;
// }
//
// class _PageLoadingView extends StatelessWidget {
//   const _PageLoadingView();
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       height: 480,
//       color: Colors.white,
//       alignment: Alignment.center,
//       child: const CircularProgressIndicator.adaptive(),
//     );
//   }
// }
//
// class _PageErrorView extends StatelessWidget {
//   const _PageErrorView({required this.pageNumber, required this.onRetry});
//
//   final int pageNumber;
//   final VoidCallback onRetry;
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       height: 220,
//       color: Colors.white,
//       alignment: Alignment.center,
//       child: Column(
//         mainAxisSize: MainAxisSize.min,
//         children: <Widget>[
//           const Icon(Icons.broken_image_outlined, size: 40),
//           const SizedBox(height: 8),
//           Text(
//             'Unable to render page '
//             '$pageNumber',
//           ),
//           const SizedBox(height: 8),
//           TextButton.icon(
//             onPressed: onRetry,
//             icon: const Icon(Icons.refresh),
//             label: const Text('Retry'),
//           ),
//         ],
//       ),
//     );
//   }
// }

///////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////

/*
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/native_pdf_page_size.dart';
import '../platform/native_pdf_channel.dart';

class NativePdfPage extends StatefulWidget {
  const NativePdfPage({
    super.key,
    required this.documentId,
    required this.pageIndex,
    required this.targetWidth,
    required this.spacing,
    required this.cacheRead,
    required this.cacheWrite,
  });

  final String documentId;
  final int pageIndex;
  final int targetWidth;
  final double spacing;

  final Uint8List? Function(String key) cacheRead;

  final void Function(String key, Uint8List bytes) cacheWrite;

  @override
  State<NativePdfPage> createState() => _NativePdfPageState();
}

class _NativePdfPageState extends State<NativePdfPage>
    with SingleTickerProviderStateMixin {
  static const double _minScale = 1.0;
  static const double _doubleTapScale = 2.5;
  static const double _maxScale = 4.0;

  static const Duration _zoomDuration = Duration(milliseconds: 250);

  static const Duration _doubleTapTimeout = Duration(milliseconds: 300);

  static const double _doubleTapDistance = 40.0;

  static const double _moveTolerance = 18.0;

  static const double _scaleTolerance = 0.02;

  late Future<_PagePayload> _future;

  late final TransformationController _transformationController;

  late final AnimationController _animationController;

  Animation<Matrix4>? _matrixAnimation;

  DateTime? _lastTapTime;
  Offset? _lastTapPosition;

  Offset? _pointerDownPosition;

  final Set<int> _activePointers = <int>{};

  bool _pointerMoved = false;
  bool _multiTouchGesture = false;

  @override
  void initState() {
    super.initState();

    _transformationController = TransformationController();

    _animationController = AnimationController(
      vsync: this,
      duration: _zoomDuration,
    );

    _future = _load();
  }

  @override
  void didUpdateWidget(covariant NativePdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.documentId != widget.documentId ||
        oldWidget.pageIndex != widget.pageIndex ||
        oldWidget.targetWidth != widget.targetWidth) {
      _resetInteractionState();

      _future = _load();
    }
  }

  @override
  void dispose() {
    _matrixAnimation?.removeListener(_handleAnimationTick);

    _animationController.dispose();

    _transformationController.dispose();

    super.dispose();
  }

  String get _cacheKey {
    return '${widget.documentId}:'
        '${widget.pageIndex}:'
        '${widget.targetWidth}';
  }

  Future<_PagePayload> _load() async {
    final NativePdfPageSize size = await NativePdfChannel.getPageSize(
      documentId: widget.documentId,
      pageIndex: widget.pageIndex,
    );

    Uint8List? bytes = widget.cacheRead(_cacheKey);

    if (bytes == null) {
      bytes = await NativePdfChannel.renderPage(
        documentId: widget.documentId,
        pageIndex: widget.pageIndex,
        targetWidth: widget.targetWidth,
      );

      widget.cacheWrite(_cacheKey, bytes);
    }

    return _PagePayload(size: size, bytes: bytes);
  }

  void _resetInteractionState() {
    _animationController.stop();

    _matrixAnimation?.removeListener(_handleAnimationTick);

    _matrixAnimation = null;

    _transformationController.value = Matrix4.identity();

    _lastTapTime = null;
    _lastTapPosition = null;
    _pointerDownPosition = null;

    _activePointers.clear();

    _pointerMoved = false;
    _multiTouchGesture = false;
  }

  void _handlePointerDown(PointerDownEvent event) {
    _activePointers.add(event.pointer);

    if (_activePointers.length == 1) {
      _pointerDownPosition = event.localPosition;

      _pointerMoved = false;
      _multiTouchGesture = false;
    } else {
      // Two or more fingers means pinch/pan.
      // Never treat it as a double tap.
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

    if ((event.localPosition - start).distance > _moveTolerance) {
      _pointerMoved = true;
    }
  }

  void _handlePointerUp(PointerUpEvent event) {
    final bool wasSinglePointer = _activePointers.length == 1;

    final bool isTapCandidate =
        wasSinglePointer && !_multiTouchGesture && !_pointerMoved;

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

      _handleDoubleTap(position);

      return;
    }

    _lastTapTime = now;
    _lastTapPosition = position;
  }

  void _handleDoubleTap(Offset position) {
    final double currentScale = _transformationController.value
        .getMaxScaleOnAxis();

    final bool isZoomed = currentScale > _minScale + _scaleTolerance;

    if (isZoomed) {
      _animateTo(Matrix4.identity());

      return;
    }

    _animateTo(_createZoomMatrix(position: position, scale: _doubleTapScale));
  }

  Matrix4 _createZoomMatrix({required Offset position, required double scale}) {
    final double translateX = -position.dx * (scale - 1);

    final double translateY = -position.dy * (scale - 1);

    return Matrix4.identity()
      ..translate(translateX, translateY)
      ..scale(scale);
  }

  void _animateTo(Matrix4 target) {
    _animationController.stop();

    _matrixAnimation?.removeListener(_handleAnimationTick);

    final Matrix4 begin = Matrix4.copy(_transformationController.value);

    _matrixAnimation = Matrix4Tween(begin: begin, end: target).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOutCubic),
    );

    _matrixAnimation!.addListener(_handleAnimationTick);

    _animationController
      ..reset()
      ..forward();
  }

  void _handleAnimationTick() {
    final Animation<Matrix4>? animation = _matrixAnimation;

    if (animation == null) {
      return;
    }

    _transformationController.value = animation.value;
  }

  void _handleInteractionStart(ScaleStartDetails details) {
    // If user starts pinch/pan while double-tap
    // animation is running, stop animation immediately.
    if (_animationController.isAnimating) {
      _animationController.stop();

      _matrixAnimation?.removeListener(_handleAnimationTick);

      _matrixAnimation = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 8, right: 8, bottom: widget.spacing),
      child: FutureBuilder<_PagePayload>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_PagePayload> snapshot) {
          if (snapshot.hasError) {
            return _PageErrorView(
              pageNumber: widget.pageIndex + 1,
              onRetry: () {
                setState(() {
                  _future = _load();
                });
              },
            );
          }

          if (!snapshot.hasData) {
            return const _PageLoadingView();
          }

          final _PagePayload payload = snapshot.requireData;

          return AspectRatio(
            aspectRatio: payload.size.aspectRatio,
            child: Material(
              color: Colors.white,
              elevation: 1,
              clipBehavior: Clip.hardEdge,
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _handlePointerDown,
                onPointerMove: _handlePointerMove,
                onPointerUp: _handlePointerUp,
                onPointerCancel: _handlePointerCancel,
                child: InteractiveViewer(
                  transformationController: _transformationController,

                  minScale: _minScale,
                  maxScale: _maxScale,

                  panEnabled: true,
                  scaleEnabled: true,

                  // Important for natural PDF zoom.
                  panAxis: PanAxis.free,

                  // Allows content movement while zoomed.
                  boundaryMargin: const EdgeInsets.all(20),

                  clipBehavior: Clip.hardEdge,

                  onInteractionStart: _handleInteractionStart,

                  child: SizedBox.expand(
                    child: Image.memory(
                      payload.bytes,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PagePayload {
  const _PagePayload({required this.size, required this.bytes});

  final NativePdfPageSize size;
  final Uint8List bytes;
}

class _PageLoadingView extends StatelessWidget {
  const _PageLoadingView();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 480,
      color: Colors.white,
      alignment: Alignment.center,
      child: const CircularProgressIndicator.adaptive(),
    );
  }
}

class _PageErrorView extends StatelessWidget {
  const _PageErrorView({required this.pageNumber, required this.onRetry});

  final int pageNumber;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      color: Colors.white,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.broken_image_outlined, size: 40),
          const SizedBox(height: 8),
          Text(
            'Unable to render page '
            '$pageNumber',
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
*/

///////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////////////////////////////////////////

/*
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/native_pdf_page_size.dart';
import '../platform/native_pdf_channel.dart';

class NativePdfPage extends StatefulWidget {
  const NativePdfPage({
    super.key,
    required this.documentId,
    required this.pageIndex,
    required this.targetWidth,
    required this.spacing,
    required this.cacheRead,
    required this.cacheWrite,
  });

  final String documentId;
  final int pageIndex;
  final int targetWidth;
  final double spacing;

  final Uint8List? Function(String key) cacheRead;

  final void Function(String key, Uint8List bytes) cacheWrite;

  @override
  State<NativePdfPage> createState() => _NativePdfPageState();
}

class _NativePdfPageState extends State<NativePdfPage> {
  late Future<_PagePayload> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(covariant NativePdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.documentId != widget.documentId ||
        oldWidget.pageIndex != widget.pageIndex ||
        oldWidget.targetWidth != widget.targetWidth) {
      _future = _load();
    }
  }

  String get _cacheKey {
    return '${widget.documentId}:'
        '${widget.pageIndex}:'
        '${widget.targetWidth}';
  }

  Future<_PagePayload> _load() async {
    final NativePdfPageSize size = await NativePdfChannel.getPageSize(
      documentId: widget.documentId,
      pageIndex: widget.pageIndex,
    );

    Uint8List? bytes = widget.cacheRead(_cacheKey);

    if (bytes == null) {
      bytes = await NativePdfChannel.renderPage(
        documentId: widget.documentId,
        pageIndex: widget.pageIndex,
        targetWidth: widget.targetWidth,
      );

      widget.cacheWrite(_cacheKey, bytes);
    }

    return _PagePayload(size: size, bytes: bytes);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: 8, right: 8, bottom: widget.spacing),
      child: FutureBuilder<_PagePayload>(
        future: _future,
        builder: (BuildContext context, AsyncSnapshot<_PagePayload> snapshot) {
          if (snapshot.hasError) {
            return _PageErrorView(
              pageNumber: widget.pageIndex + 1,
              onRetry: () {
                setState(() {
                  _future = _load();
                });
              },
            );
          }

          if (!snapshot.hasData) {
            return const _PageLoadingView();
          }

          final _PagePayload payload = snapshot.requireData;

          return RepaintBoundary(
            child: AspectRatio(
              aspectRatio: payload.size.aspectRatio,
              child: Material(
                color: Colors.white,
                elevation: 1,
                clipBehavior: Clip.hardEdge,
                child: Image.memory(
                  payload.bytes,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PagePayload {
  const _PagePayload({required this.size, required this.bytes});

  final NativePdfPageSize size;
  final Uint8List bytes;
}

class _PageLoadingView extends StatelessWidget {
  const _PageLoadingView();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 480,
      color: Colors.white,
      alignment: Alignment.center,
      child: const CircularProgressIndicator.adaptive(),
    );
  }
}

class _PageErrorView extends StatelessWidget {
  const _PageErrorView({required this.pageNumber, required this.onRetry});

  final int pageNumber;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      color: Colors.white,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const Icon(Icons.broken_image_outlined, size: 40),
          const SizedBox(height: 8),
          Text(
            'Unable to render page '
            '$pageNumber',
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}
*/

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/native_pdf_builders.dart';
import '../models/native_pdf_page_size.dart';
import '../platform/native_pdf_channel.dart';

class NativePdfPage extends StatefulWidget {
  const NativePdfPage({
    super.key,
    required this.documentId,
    required this.pageIndex,
    required this.pageSize,
    required this.targetWidth,
    required this.spacing,
    required this.horizontalPadding,
    required this.cacheRead,
    required this.cacheWrite,
    this.loadingBuilder,
    this.errorBuilder,
  });

  final String documentId;

  final int pageIndex;

  /// Already loaded by the document-level layout service.
  ///
  /// This prevents every page widget from calling
  /// NativePdfChannel.getPageSize() again.
  final NativePdfPageSize pageSize;

  final int targetWidth;

  final double spacing;

  final double horizontalPadding;

  final Uint8List? Function(String key) cacheRead;

  final void Function(String key, Uint8List bytes) cacheWrite;

  final NativePdfPageLoadingBuilder? loadingBuilder;

  final NativePdfPageErrorBuilder? errorBuilder;

  @override
  State<NativePdfPage> createState() => _NativePdfPageState();
}

class _NativePdfPageState extends State<NativePdfPage> {
  late final ValueNotifier<_NativePdfPageStateValue> _stateNotifier;

  int _loadGeneration = 0;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    _stateNotifier = ValueNotifier<_NativePdfPageStateValue>(
      const _NativePdfPageLoading(),
    );

    _startLoad();
  }

  @override
  void didUpdateWidget(covariant NativePdfPage oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool renderSourceChanged =
        oldWidget.documentId != widget.documentId ||
        oldWidget.pageIndex != widget.pageIndex ||
        oldWidget.targetWidth != widget.targetWidth;

    if (renderSourceChanged) {
      _startLoad();
    }
  }

  String get _cacheKey {
    return '${widget.documentId}:'
        '${widget.pageIndex}:'
        '${widget.targetWidth}';
  }

  void _startLoad() {
    final int generation = ++_loadGeneration;

    _stateNotifier.value = const _NativePdfPageLoading();

    unawaited(_load(generation: generation));
  }

  Future<void> _load({required int generation}) async {
    try {
      Uint8List? bytes = widget.cacheRead(_cacheKey);

      if (bytes == null) {
        bytes = await NativePdfChannel.renderPage(
          documentId: widget.documentId,
          pageIndex: widget.pageIndex,
          targetWidth: widget.targetWidth,
        );

        if (!_isCurrentGeneration(generation)) {
          return;
        }

        if (bytes.isEmpty) {
          throw StateError(
            'Native renderer returned empty bytes '
            'for page ${widget.pageIndex + 1}.',
          );
        }

        widget.cacheWrite(_cacheKey, bytes);
      }

      if (!_isCurrentGeneration(generation)) {
        return;
      }

      _stateNotifier.value = _NativePdfPageLoaded(bytes: bytes);
    } catch (error, stackTrace) {
      if (!_isCurrentGeneration(generation)) {
        return;
      }

      debugPrint(
        'NativePdfPage render failed.\n'
        'Document: ${widget.documentId}\n'
        'Page: ${widget.pageIndex}\n'
        'Target width: ${widget.targetWidth}\n'
        'Error: $error\n'
        'Stack trace: $stackTrace',
      );

      _stateNotifier.value = _NativePdfPageError(error: error);
    }
  }

  bool _isCurrentGeneration(int generation) {
    return !_disposed && mounted && generation == _loadGeneration;
  }

  void _retry() {
    if (_disposed) {
      return;
    }

    _startLoad();
  }

  Widget _buildLoading(BuildContext context) {
    final NativePdfPageLoadingBuilder? builder = widget.loadingBuilder;

    if (builder != null) {
      return builder(context, widget.pageIndex);
    }

    return const _PageLoadingView();
  }

  Widget _buildError(BuildContext context, Object error) {
    final NativePdfPageErrorBuilder? builder = widget.errorBuilder;

    if (builder != null) {
      return builder(context, widget.pageIndex, error, _retry);
    }

    return _PageErrorView(pageNumber: widget.pageIndex + 1, onRetry: _retry);
  }

  Widget _buildLoaded(Uint8List bytes) {
    return Material(
      color: Colors.white,
      elevation: 1,
      clipBehavior: Clip.hardEdge,
      child: Image.memory(
        bytes,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder:
            (BuildContext context, Object error, StackTrace? stackTrace) {
              return _buildError(context, error);
            },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: widget.horizontalPadding,
        right: widget.horizontalPadding,
        bottom: widget.spacing,
      ),
      child: AspectRatio(
        aspectRatio: widget.pageSize.aspectRatio,
        child: ValueListenableBuilder<_NativePdfPageStateValue>(
          valueListenable: _stateNotifier,
          builder:
              (
                BuildContext context,
                _NativePdfPageStateValue state,
                Widget? child,
              ) {
                return switch (state) {
                  _NativePdfPageLoading() => _buildLoading(context),
                  _NativePdfPageLoaded() => _buildLoaded(state.bytes),
                  _NativePdfPageError() => _buildError(context, state.error),
                };
              },
        ),
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;

    _loadGeneration++;

    _stateNotifier.dispose();

    super.dispose();
  }
}

sealed class _NativePdfPageStateValue {
  const _NativePdfPageStateValue();
}

final class _NativePdfPageLoading extends _NativePdfPageStateValue {
  const _NativePdfPageLoading();
}

final class _NativePdfPageLoaded extends _NativePdfPageStateValue {
  const _NativePdfPageLoaded({required this.bytes});

  final Uint8List bytes;
}

final class _NativePdfPageError extends _NativePdfPageStateValue {
  const _NativePdfPageError({required this.error});

  final Object error;
}

class _PageLoadingView extends StatelessWidget {
  const _PageLoadingView();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator.adaptive(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation<Color>(
              Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PageErrorView extends StatelessWidget {
  const _PageErrorView({required this.pageNumber, required this.onRetry});

  final int pageNumber;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.broken_image_outlined,
                size: 36,
                color: Theme.of(context).colorScheme.error,
              ),
              const SizedBox(height: 8),
              Text(
                'Unable to render page $pageNumber',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
