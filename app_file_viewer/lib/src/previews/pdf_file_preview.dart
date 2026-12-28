import 'dart:io';

import 'package:flutter/material.dart';
import 'package:native_pdf_viewer/native_pdf_viewer.dart';

class PdfFilePreview extends StatefulWidget {
  const PdfFilePreview({
    super.key,
    required this.file,
    this.config = const NativePdfViewConfig(),
    this.controller,
    this.onDocumentLoaded,
    this.onPageChanged,
    this.onError,
  });

  final File file;

  final NativePdfViewConfig config;

  final NativePdfController? controller;

  final ValueChanged<NativePdfDocumentInfo>? onDocumentLoaded;

  final ValueChanged<int>? onPageChanged;

  final ValueChanged<Object>? onError;

  @override
  State<PdfFilePreview> createState() => _PdfFilePreviewState();
}

class _PdfFilePreviewState extends State<PdfFilePreview> {
  late NativePdfController _controller;

  late bool _ownsController;

  int _documentGeneration = 0;

  @override
  void initState() {
    super.initState();

    _attachController();
  }

  @override
  void didUpdateWidget(covariant PdfFilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    final bool controllerChanged = oldWidget.controller != widget.controller;

    final bool fileChanged = oldWidget.file.path != widget.file.path;

    if (controllerChanged) {
      _detachController();
      _attachController();
    }

    if (fileChanged) {
      _documentGeneration++;
    }
  }

  void _attachController() {
    _ownsController = widget.controller == null;

    _controller = widget.controller ?? NativePdfController();
  }

  void _detachController() {
    if (_ownsController) {
      _controller.dispose();
    }
  }

  void _handleDocumentLoaded(NativePdfDocumentInfo document) {
    widget.onDocumentLoaded?.call(document);
  }

  void _handlePageChanged(int pageIndex) {
    widget.onPageChanged?.call(pageIndex);
  }

  void _handleError(Object error) {
    widget.onError?.call(error);
  }

  @override
  Widget build(BuildContext context) {
    return NativePdfView.file(
      widget.file,
      key: ValueKey<String>(
        '${widget.file.path}:'
        '$_documentGeneration',
      ),
      controller: _controller,
      config: widget.config,
      onDocumentLoaded: _handleDocumentLoaded,
      onPageChanged: _handlePageChanged,
      onError: _handleError,
    );
  }

  @override
  void dispose() {
    _detachController();

    super.dispose();
  }
}
