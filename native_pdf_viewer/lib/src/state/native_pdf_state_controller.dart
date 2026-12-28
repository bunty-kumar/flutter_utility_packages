import 'package:flutter/foundation.dart';

import '../models/native_pdf_document_info.dart';
import '../models/native_pdf_view_state.dart';

class NativePdfStateController extends ValueNotifier<NativePdfViewState> {
  NativePdfStateController() : super(const NativePdfViewState.initial());

  void setLoading() {
    value = NativePdfViewState(
      isLoading: true,
      currentPage: 0,
      isZoomed: false,
      document: null,
      error: null,
    );
  }

  void setDocument(NativePdfDocumentInfo document) {
    value = NativePdfViewState(
      isLoading: false,
      currentPage: 0,
      isZoomed: false,
      document: document,
      error: null,
    );
  }

  void setError(Object error) {
    value = NativePdfViewState(
      isLoading: false,
      currentPage: value.currentPage,
      isZoomed: value.isZoomed,
      document: value.document,
      error: error,
    );
  }

  void setCurrentPage(int pageIndex) {
    if (value.currentPage == pageIndex) {
      return;
    }

    value = value.copyWith(currentPage: pageIndex);
  }

  void setZoomed(bool isZoomed) {
    if (value.isZoomed == isZoomed) {
      return;
    }

    value = value.copyWith(isZoomed: isZoomed);
  }

  void reset() {
    value = const NativePdfViewState.initial();
  }
}
