import 'dart:async';

import 'package:flutter/material.dart';
import 'package:native_pdf_viewer/native_pdf_viewer.dart';

import '../models/app_file_config.dart';
import '../models/app_file_source.dart';
import '../models/app_file_type.dart';
import '../previews/image_file_preview.dart';
import '../previews/pdf_file_preview.dart';
import '../previews/spreadsheet_file_preview.dart';
import '../services/file_resolver.dart';

typedef AppFileLoadingBuilder =
    Widget Function(BuildContext context, AppFileLoadingInfo info);

typedef AppFileErrorBuilder =
    Widget Function(BuildContext context, Object error, VoidCallback retry);

typedef AppFileResolvedCallback = void Function(ResolvedAppFile file);

@immutable
class AppFileLoadingInfo {
  const AppFileLoadingInfo({this.receivedBytes = 0, this.totalBytes});

  final int receivedBytes;

  final int? totalBytes;

  bool get hasProgress => receivedBytes > 0 || totalBytes != null;

  double? get progress {
    final int? total = totalBytes;

    if (total == null || total <= 0) {
      return null;
    }

    return (receivedBytes / total).clamp(0.0, 1.0).toDouble();
  }
}

enum AppFileViewerStatus { loading, loaded, error }

@immutable
class AppFileViewerState {
  const AppFileViewerState._({
    required this.status,
    this.file,
    this.error,
    this.loadingInfo = const AppFileLoadingInfo(),
  });

  const AppFileViewerState.loading({
    AppFileLoadingInfo loadingInfo = const AppFileLoadingInfo(),
  }) : this._(status: AppFileViewerStatus.loading, loadingInfo: loadingInfo);

  const AppFileViewerState.loaded(ResolvedAppFile file)
    : this._(status: AppFileViewerStatus.loaded, file: file);

  const AppFileViewerState.error(Object error)
    : this._(status: AppFileViewerStatus.error, error: error);

  final AppFileViewerStatus status;

  final ResolvedAppFile? file;

  final Object? error;

  final AppFileLoadingInfo loadingInfo;

  bool get isLoading => status == AppFileViewerStatus.loading;

  bool get isLoaded => status == AppFileViewerStatus.loaded;

  bool get hasError => status == AppFileViewerStatus.error;
}

class AppFileViewer extends StatefulWidget {
  const AppFileViewer({
    super.key,
    required this.source,
    this.config = const AppFileConfig(),
    this.resolver,
    this.pdfController,
    this.onResolved,
    this.onError,
    this.onDownloadProgress,
    this.onPdfDocumentLoaded,
    this.onPdfPageChanged,
    this.loadingBuilder,
    this.errorBuilder,
  });

  /// Local file, local path, network URL,
  /// or in-memory bytes.
  final AppFileSource source;

  /// Global file-viewer configuration.
  final AppFileConfig config;

  /// Optional externally managed resolver.
  ///
  /// When null, this widget creates and disposes
  /// its own [AppFileResolver].
  final AppFileResolver? resolver;

  /// Optional externally managed PDF controller.
  ///
  /// Ownership always remains with the caller.
  final NativePdfController? pdfController;

  /// Called after the source resolves successfully.
  final AppFileResolvedCallback? onResolved;

  /// Called for resolver or preview errors.
  final ValueChanged<Object>? onError;

  /// Called while a network file downloads.
  final AppDownloadProgress? onDownloadProgress;

  /// Forwarded to [PdfFilePreview].
  final ValueChanged<NativePdfDocumentInfo>? onPdfDocumentLoaded;

  /// Zero-based PDF page index.
  final ValueChanged<int>? onPdfPageChanged;

  /// Optional custom loading UI.
  final AppFileLoadingBuilder? loadingBuilder;

  /// Optional custom resolver error UI.
  final AppFileErrorBuilder? errorBuilder;

  @override
  State<AppFileViewer> createState() => _AppFileViewerState();
}

class _AppFileViewerState extends State<AppFileViewer> {
  late AppFileResolver _resolver;

  late bool _ownsResolver;

  late final ValueNotifier<AppFileViewerState> _state;

  int _requestGeneration = 0;

  bool _disposed = false;

  @override
  void initState() {
    super.initState();

    _attachResolver();

    _state = ValueNotifier<AppFileViewerState>(
      const AppFileViewerState.loading(),
    );

    unawaited(_resolve());
  }

  @override
  void didUpdateWidget(covariant AppFileViewer oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool resolverChanged = oldWidget.resolver != widget.resolver;

    final bool sourceChanged = !_sameSource(oldWidget.source, widget.source);

    final bool resolutionConfigChanged = _resolutionConfigChanged(
      oldWidget.config,
      widget.config,
    );

    if (resolverChanged) {
      _replaceResolver();

      unawaited(_resolve());

      return;
    }

    if (sourceChanged || resolutionConfigChanged) {
      unawaited(_resolve());
    }
  }

  void _attachResolver() {
    _ownsResolver = widget.resolver == null;

    _resolver = widget.resolver ?? AppFileResolver();
  }

  void _replaceResolver() {
    _requestGeneration++;

    if (_ownsResolver) {
      _resolver.dispose();
    }

    _attachResolver();
  }

  bool _resolutionConfigChanged(AppFileConfig first, AppFileConfig second) {
    return first.maxFileSizeBytes != second.maxFileSizeBytes ||
        first.enableRemoteCache != second.enableRemoteCache ||
        first.connectionTimeout != second.connectionTimeout ||
        first.receiveTimeout != second.receiveTimeout;
  }

  Future<void> _resolve() async {
    if (_disposed) {
      return;
    }

    final int generation = ++_requestGeneration;

    final AppFileSource source = widget.source;

    final AppFileConfig config = widget.config;

    final AppFileResolver resolver = _resolver;

    final AppDownloadProgress? downloadProgressCallback =
        widget.onDownloadProgress;

    _state.value = const AppFileViewerState.loading();

    try {
      final ResolvedAppFile resolved = await resolver.resolve(
        source: source,
        config: config,
        onProgress: (int receivedBytes, int? totalBytes) {
          if (_disposed || generation != _requestGeneration) {
            return;
          }

          _state.value = AppFileViewerState.loading(
            loadingInfo: AppFileLoadingInfo(
              receivedBytes: receivedBytes,
              totalBytes: totalBytes,
            ),
          );

          downloadProgressCallback?.call(receivedBytes, totalBytes);
        },
      );

      if (_disposed || generation != _requestGeneration) {
        return;
      }

      _state.value = AppFileViewerState.loaded(resolved);

      widget.onResolved?.call(resolved);
    } catch (error) {
      if (_disposed || generation != _requestGeneration) {
        return;
      }

      _state.value = AppFileViewerState.error(error);

      widget.onError?.call(error);
    }
  }

  void _retry() {
    if (_disposed) {
      return;
    }

    unawaited(_resolve());
  }

  bool _sameSource(AppFileSource first, AppFileSource second) {
    return switch ((first, second)) {
      (
        AppLocalFileSource(:final file),
        AppLocalFileSource(file: final secondFile),
      ) =>
        file.path == secondFile.path,

      (
        AppPathFileSource(:final path),
        AppPathFileSource(path: final secondPath),
      ) =>
        path == secondPath,

      (
        AppNetworkFileSource(:final url, :final headers, :final cacheKey),
        AppNetworkFileSource(
          url: final secondUrl,
          headers: final secondHeaders,
          cacheKey: final secondCacheKey,
        ),
      ) =>
        url == secondUrl &&
            cacheKey == secondCacheKey &&
            _sameHeaders(headers, secondHeaders),

      (
        AppMemoryFileSource(:final bytes, :final fileName, :final cacheKey),
        AppMemoryFileSource(
          bytes: final secondBytes,
          fileName: final secondFileName,
          cacheKey: final secondCacheKey,
        ),
      ) =>
        identical(bytes, secondBytes) &&
            fileName == secondFileName &&
            cacheKey == secondCacheKey,

      _ => false,
    };
  }

  bool _sameHeaders(Map<String, String> first, Map<String, String> second) {
    if (identical(first, second)) {
      return true;
    }

    if (first.length != second.length) {
      return false;
    }

    for (final MapEntry<String, String> entry in first.entries) {
      if (second[entry.key] != entry.value) {
        return false;
      }
    }

    return true;
  }

  void _handlePreviewError(Object error) {
    if (_disposed) {
      return;
    }

    widget.onError?.call(error);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppFileViewerState>(
      valueListenable: _state,
      builder: (BuildContext context, AppFileViewerState state, Widget? child) {
        return switch (state.status) {
          AppFileViewerStatus.loading => _buildLoading(
            context,
            state.loadingInfo,
          ),

          AppFileViewerStatus.loaded => _buildResolvedFile(state.file!),

          AppFileViewerStatus.error => _buildError(context, state.error!),
        };
      },
    );
  }

  Widget _buildLoading(BuildContext context, AppFileLoadingInfo info) {
    final AppFileLoadingBuilder? builder = widget.loadingBuilder;

    if (builder != null) {
      return builder(context, info);
    }

    return _DefaultFileLoadingView(info: info);
  }

  Widget _buildError(BuildContext context, Object error) {
    final AppFileErrorBuilder? builder = widget.errorBuilder;

    if (builder != null) {
      return builder(context, error, _retry);
    }

    return _DefaultFileErrorView(error: error, onRetry: _retry);
  }

  Widget _buildResolvedFile(ResolvedAppFile resolved) {
    return switch (resolved.type) {
      AppFileType.pdf => PdfFilePreview(
        key: ValueKey<String>('pdf:${resolved.file.path}'),
        file: resolved.file,
        config: widget.config.pdf,
        controller: widget.pdfController,
        onDocumentLoaded: widget.onPdfDocumentLoaded,
        onPageChanged: widget.onPdfPageChanged,
        onError: _handlePreviewError,
      ),

      AppFileType.image => ImageFilePreview(
        key: ValueKey<String>('image:${resolved.file.path}'),
        file: resolved.file,
        config: widget.config.image,
        onError: _handlePreviewError,
      ),

      AppFileType.csv || AppFileType.xlsx => SpreadsheetFilePreview(
        key: ValueKey<String>(
          'spreadsheet:'
          '${resolved.file.path}:'
          '${resolved.type.name}',
        ),
        filePath: resolved.file.path,
        fileType: resolved.type,
        config: widget.config.spreadsheet,
      ),
    };
  }

  @override
  void dispose() {
    _disposed = true;

    _requestGeneration++;

    if (_ownsResolver) {
      _resolver.dispose();
    }

    _state.dispose();

    super.dispose();
  }
}

class _DefaultFileLoadingView extends StatelessWidget {
  const _DefaultFileLoadingView({required this.info});

  final AppFileLoadingInfo info;

  @override
  Widget build(BuildContext context) {
    final double? progress = info.progress;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator.adaptive(
                value: progress,
                strokeWidth: 2,
              ),
            ),
            if (info.hasProgress) ...<Widget>[
              const SizedBox(height: 16),
              Text(_progressText(info), textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }

  String _progressText(AppFileLoadingInfo info) {
    final int? total = info.totalBytes;

    if (total != null && total > 0) {
      final double percent = (info.receivedBytes / total).clamp(0.0, 1.0) * 100;

      return 'Loading '
          '${percent.toStringAsFixed(0)}%';
    }

    if (info.receivedBytes > 0) {
      return 'Loading '
          '${_formatBytes(info.receivedBytes)}';
    }

    return 'Loading file...';
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    }

    final double kilobytes = bytes / 1024;

    if (kilobytes < 1024) {
      return '${kilobytes.toStringAsFixed(1)} KB';
    }

    final double megabytes = kilobytes / 1024;

    return '${megabytes.toStringAsFixed(1)} MB';
  }
}

class _DefaultFileErrorView extends StatelessWidget {
  const _DefaultFileErrorView({required this.error, required this.onRetry});

  final Object error;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(error.toString(), textAlign: TextAlign.center),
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
