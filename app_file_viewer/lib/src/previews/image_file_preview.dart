import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/app_file_config.dart';

class ImageFilePreview extends StatefulWidget {
  const ImageFilePreview({
    super.key,
    required this.file,
    this.config = const AppImageConfig(),
    this.onLoaded,
    this.onError,
  });

  /// Resolved local image file.
  ///
  /// Network and memory sources should be resolved
  /// before reaching this preview.
  final File file;

  final AppImageConfig config;

  final ValueChanged<ui.Image>? onLoaded;

  final ValueChanged<Object>? onError;

  @override
  State<ImageFilePreview> createState() => _ImageFilePreviewState();
}

class _ImageFilePreviewState extends State<ImageFilePreview>
    with SingleTickerProviderStateMixin {
  late final TransformationController _transformationController;

  late final AnimationController _animationController;

  final ValueNotifier<_ImagePreviewState> _state =
      ValueNotifier<_ImagePreviewState>(const _ImagePreviewState.loading());

  ImageProvider<Object>? _imageProvider;

  ImageStream? _imageStream;

  ImageStreamListener? _imageStreamListener;

  Animation<Matrix4>? _transformAnimation;

  Offset _doubleTapPosition = Offset.zero;

  int _loadGeneration = 0;

  bool _disposed = false;

  bool _didLoadInitialImage = false;

  @override
  void initState() {
    super.initState();

    _transformationController = TransformationController();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_handleTransformAnimation);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    if (_didLoadInitialImage) {
      return;
    }

    _didLoadInitialImage = true;
    _loadImage();
  }

  @override
  void didUpdateWidget(covariant ImageFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool fileChanged = oldWidget.file.path != widget.file.path;

    final bool configChanged = oldWidget.config != widget.config;

    if (fileChanged) {
      unawaited(_replaceImage(oldFile: oldWidget.file));
      return;
    }

    if (configChanged) {
      _handleConfigChanged(oldWidget.config);
    }
  }

  void _handleConfigChanged(AppImageConfig oldConfig) {
    final bool scaleRangeChanged =
        oldConfig.minScale != widget.config.minScale ||
        oldConfig.maxScale != widget.config.maxScale;

    if (!scaleRangeChanged) {
      return;
    }

    final double currentScale = _currentScale;

    if (currentScale < widget.config.minScale ||
        currentScale > widget.config.maxScale) {
      _animateToScale(
        currentScale
            .clamp(widget.config.minScale, widget.config.maxScale)
            .toDouble(),
        focalPoint: _viewportCenter,
      );
    }
  }

  Future<void> _replaceImage({required File oldFile}) async {
    _loadGeneration++;

    _detachImageStream();

    _animationController.stop();

    _transformAnimation = null;

    _transformationController.value = Matrix4.identity();

    _state.value = const _ImagePreviewState.loading();

    final ImageProvider<Object>? oldProvider = _imageProvider;

    _imageProvider = null;

    if (oldProvider != null) {
      try {
        await oldProvider.evict();
      } catch (_) {
        // Cache eviction failure must not prevent
        // loading the replacement image.
      }
    } else {
      try {
        await FileImage(oldFile).evict();
      } catch (_) {
        // Ignore cache eviction failure.
      }
    }

    if (_disposed || !mounted) {
      return;
    }

    _loadImage();
  }

  void _loadImage() {
    if (_disposed) {
      return;
    }

    final int generation = ++_loadGeneration;

    _detachImageStream();

    _state.value = const _ImagePreviewState.loading();

    final FileImage provider = FileImage(widget.file);

    _imageProvider = provider;

    final ImageStream stream = provider.resolve(
      createLocalImageConfiguration(context),
    );

    late final ImageStreamListener listener;

    listener = ImageStreamListener(
      (ImageInfo imageInfo, bool synchronousCall) {
        if (_disposed || generation != _loadGeneration) {
          return;
        }

        _state.value = _ImagePreviewState.loaded(imageInfo.image);

        widget.onLoaded?.call(imageInfo.image);
      },
      onError: (Object error, StackTrace? stackTrace) {
        if (_disposed || generation != _loadGeneration) {
          return;
        }

        _state.value = _ImagePreviewState.error(error);

        widget.onError?.call(error);
      },
    );

    _imageStream = stream;
    _imageStreamListener = listener;

    stream.addListener(listener);
  }

  void _retry() {
    if (_disposed) {
      return;
    }

    unawaited(_retryInternal());
  }

  Future<void> _retryInternal() async {
    _loadGeneration++;

    _detachImageStream();

    _animationController.stop();

    _transformAnimation = null;

    _transformationController.value = Matrix4.identity();

    final ImageProvider<Object>? provider = _imageProvider;

    if (provider != null) {
      try {
        await provider.evict();
      } catch (_) {
        // Retry should continue even when eviction fails.
      }
    }

    if (_disposed || !mounted) {
      return;
    }

    _loadImage();
  }

  void _detachImageStream() {
    final ImageStream? stream = _imageStream;

    final ImageStreamListener? listener = _imageStreamListener;

    if (stream != null && listener != null) {
      stream.removeListener(listener);
    }

    _imageStream = null;
    _imageStreamListener = null;
  }

  void _handleTransformAnimation() {
    final Animation<Matrix4>? animation = _transformAnimation;

    if (animation == null || _disposed) {
      return;
    }

    _transformationController.value = animation.value;
  }

  void _handleDoubleTapDown(TapDownDetails details) {
    _doubleTapPosition = details.localPosition;
  }

  void _handleDoubleTap() {
    if (!widget.config.enableZoom || !widget.config.enableDoubleTapZoom) {
      return;
    }

    final double currentScale = _currentScale;

    final double minScale = widget.config.minScale;

    final double targetZoomScale = widget.config.doubleTapScale
        .clamp(minScale, widget.config.maxScale)
        .toDouble();

    final bool isZoomed = currentScale > minScale + 0.01;

    if (isZoomed) {
      _animateToMatrix(Matrix4.identity());
      return;
    }

    _animateToScale(targetZoomScale, focalPoint: _doubleTapPosition);
  }

  void _animateToScale(double targetScale, {required Offset focalPoint}) {
    final double safeTargetScale = targetScale
        .clamp(widget.config.minScale, widget.config.maxScale)
        .toDouble();

    if (safeTargetScale <= widget.config.minScale + 0.001) {
      _animateToMatrix(Matrix4.identity());
      return;
    }

    final Matrix4 targetMatrix = Matrix4.identity()
      ..translate(focalPoint.dx, focalPoint.dy)
      ..scale(safeTargetScale, safeTargetScale)
      ..translate(-focalPoint.dx, -focalPoint.dy);

    _animateToMatrix(targetMatrix);
  }

  void _animateToMatrix(Matrix4 target) {
    _animationController.stop();

    _transformAnimation =
        Matrix4Tween(
          begin: Matrix4.copy(_transformationController.value),
          end: target,
        ).animate(
          CurvedAnimation(
            parent: _animationController,
            curve: Curves.easeOutCubic,
          ),
        );

    _animationController.forward(from: 0);
  }

  double get _currentScale {
    return _transformationController.value.getMaxScaleOnAxis();
  }

  Offset get _viewportCenter {
    final RenderObject? renderObject = context.findRenderObject();

    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.size.center(Offset.zero);
    }

    return Offset.zero;
  }

  @override
  void dispose() {
    _disposed = true;

    _loadGeneration++;

    _detachImageStream();

    _animationController
      ..stop()
      ..removeListener(_handleTransformAnimation)
      ..dispose();

    _transformationController.dispose();

    _state.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: widget.config.backgroundColor,
      child: ValueListenableBuilder<_ImagePreviewState>(
        valueListenable: _state,
        builder:
            (BuildContext context, _ImagePreviewState state, Widget? child) {
              return switch (state.status) {
                _ImagePreviewStatus.loading => const _ImageLoadingView(),

                _ImagePreviewStatus.loaded => _buildLoadedImage(),

                _ImagePreviewStatus.error => _ImageErrorView(
                  error: state.error,
                  onRetry: _retry,
                ),
              };
            },
      ),
    );
  }

  Widget _buildLoadedImage() {
    final ImageProvider<Object>? provider = _imageProvider;

    if (provider == null) {
      return _ImageErrorView(
        error: StateError('Image provider is unavailable.'),
        onRetry: _retry,
      );
    }

    final Widget image = SizedBox.expand(
      child: Image(
        image: provider,
        fit: widget.config.fit,
        filterQuality: widget.config.filterQuality,
        gaplessPlayback: true,
        errorBuilder:
            (BuildContext context, Object error, StackTrace? stackTrace) {
              return _ImageErrorView(error: error, onRetry: _retry);
            },
      ),
    );

    if (!widget.config.enableZoom && !widget.config.enablePan) {
      return image;
    }

    final Widget viewer = InteractiveViewer(
      transformationController: _transformationController,
      minScale: widget.config.minScale,
      maxScale: widget.config.maxScale,
      panEnabled: widget.config.enablePan,
      scaleEnabled: widget.config.enableZoom,
      clipBehavior: Clip.hardEdge,
      child: image,
    );

    if (!widget.config.enableDoubleTapZoom || !widget.config.enableZoom) {
      return viewer;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onDoubleTapDown: _handleDoubleTapDown,
      onDoubleTap: _handleDoubleTap,
      child: viewer,
    );
  }
}

enum _ImagePreviewStatus { loading, loaded, error }

@immutable
class _ImagePreviewState {
  const _ImagePreviewState._({required this.status, this.image, this.error});

  const _ImagePreviewState.loading()
    : this._(status: _ImagePreviewStatus.loading);

  const _ImagePreviewState.loaded(ui.Image image)
    : this._(status: _ImagePreviewStatus.loaded, image: image);

  const _ImagePreviewState.error(Object error)
    : this._(status: _ImagePreviewStatus.error, error: error);

  final _ImagePreviewStatus status;

  final ui.Image? image;

  final Object? error;
}

class _ImageLoadingView extends StatelessWidget {
  const _ImageLoadingView();

  @override
  Widget build(BuildContext context) {
    return const Center(child: CircularProgressIndicator.adaptive());
  }
}

class _ImageErrorView extends StatelessWidget {
  const _ImageErrorView({required this.error, required this.onRetry});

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
            const Icon(Icons.broken_image_outlined, size: 48),
            const SizedBox(height: 12),
            Text(
              error?.toString() ?? 'Unable to load image.',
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
