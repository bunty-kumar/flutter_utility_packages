import 'package:flutter/foundation.dart';

import 'native_pdf_document_info.dart';

@immutable
class NativePdfViewState {
  const NativePdfViewState({
    required this.isLoading,
    required this.currentPage,
    required this.isZoomed,
    this.document,
    this.error,
  });

  const NativePdfViewState.initial()
    : isLoading = true,
      currentPage = 0,
      isZoomed = false,
      document = null,
      error = null;

  final bool isLoading;
  final int currentPage;
  final bool isZoomed;

  final NativePdfDocumentInfo? document;
  final Object? error;

  int get pageCount => document?.pageCount ?? 0;

  bool get hasError => error != null;

  NativePdfViewState copyWith({
    bool? isLoading,
    int? currentPage,
    bool? isZoomed,
    NativePdfDocumentInfo? document,
    Object? error,
    bool clearDocument = false,
    bool clearError = false,
  }) {
    return NativePdfViewState(
      isLoading: isLoading ?? this.isLoading,
      currentPage: currentPage ?? this.currentPage,
      isZoomed: isZoomed ?? this.isZoomed,
      document: clearDocument ? null : document ?? this.document,
      error: clearError ? null : error ?? this.error,
    );
  }
}
