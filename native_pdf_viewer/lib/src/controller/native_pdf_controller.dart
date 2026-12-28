import 'dart:async';

import 'package:flutter/foundation.dart';

class NativePdfController {
  final ValueNotifier<int> currentPage = ValueNotifier<int>(0);

  final ValueNotifier<double> currentScale = ValueNotifier<double>(1);

  Future<void> Function(int pageIndex)? _goToPage;

  Future<void> Function()? _zoomIn;
  Future<void> Function()? _zoomOut;
  Future<void> Function()? _resetZoom;

  int _pageCount = 0;

  int get pageCount => _pageCount;

  bool get isAttached => _goToPage != null;

  Future<void> goToPage(int pageIndex) async {
    final Future<void> Function(int)? callback = _goToPage;

    if (callback == null) {
      return;
    }

    if (pageIndex < 0 || pageIndex >= _pageCount) {
      return;
    }

    await callback(pageIndex);
  }

  Future<void> nextPage() async {
    await goToPage(currentPage.value + 1);
  }

  Future<void> previousPage() async {
    await goToPage(currentPage.value - 1);
  }

  Future<void> firstPage() async {
    await goToPage(0);
  }

  Future<void> lastPage() async {
    if (_pageCount <= 0) {
      return;
    }

    await goToPage(_pageCount - 1);
  }

  Future<void> zoomIn() async {
    await _zoomIn?.call();
  }

  Future<void> zoomOut() async {
    await _zoomOut?.call();
  }

  Future<void> resetZoom() async {
    await _resetZoom?.call();
  }

  void _attach({
    required int pageCount,
    required Future<void> Function(int) goToPage,
    required Future<void> Function() zoomIn,
    required Future<void> Function() zoomOut,
    required Future<void> Function() resetZoom,
  }) {
    _pageCount = pageCount;

    _goToPage = goToPage;
    _zoomIn = zoomIn;
    _zoomOut = zoomOut;
    _resetZoom = resetZoom;
  }

  void _setCurrentPage(int pageIndex) {
    if (currentPage.value != pageIndex) {
      currentPage.value = pageIndex;
    }
  }

  void _setCurrentScale(double scale) {
    if ((currentScale.value - scale).abs() > 0.001) {
      currentScale.value = scale;
    }
  }

  void _detach() {
    _pageCount = 0;

    _goToPage = null;
    _zoomIn = null;
    _zoomOut = null;
    _resetZoom = null;
  }

  void dispose() {
    _detach();

    currentPage.dispose();
    currentScale.dispose();
  }
}

abstract final class NativePdfControllerBinding {
  static void attach(
    NativePdfController controller, {
    required int pageCount,
    required Future<void> Function(int) goToPage,
    required Future<void> Function() zoomIn,
    required Future<void> Function() zoomOut,
    required Future<void> Function() resetZoom,
  }) {
    controller._attach(
      pageCount: pageCount,
      goToPage: goToPage,
      zoomIn: zoomIn,
      zoomOut: zoomOut,
      resetZoom: resetZoom,
    );
  }

  static void setCurrentPage(NativePdfController controller, int pageIndex) {
    controller._setCurrentPage(pageIndex);
  }

  static void setCurrentScale(NativePdfController controller, double scale) {
    controller._setCurrentScale(scale);
  }

  static void detach(NativePdfController controller) {
    controller._detach();
  }
}
