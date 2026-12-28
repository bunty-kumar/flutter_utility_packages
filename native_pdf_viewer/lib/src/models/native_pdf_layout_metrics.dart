import 'package:flutter/foundation.dart';

import 'native_pdf_page_size.dart';

@immutable
class NativePdfLayoutMetrics {
  const NativePdfLayoutMetrics({
    required this.pageExtents,
    required this.pageOffsets,
    required this.totalExtent,
    required this.viewportWidth,
  });

  factory NativePdfLayoutMetrics.empty() {
    return const NativePdfLayoutMetrics(
      pageExtents: <double>[],
      pageOffsets: <double>[],
      totalExtent: 0,
      viewportWidth: 0,
    );
  }

  final List<double> pageExtents;
  final List<double> pageOffsets;

  final double totalExtent;
  final double viewportWidth;

  int get pageCount => pageExtents.length;

  bool get isEmpty => pageExtents.isEmpty;

  double offsetForPage(int pageIndex) {
    if (pageOffsets.isEmpty) {
      return 0;
    }

    final int safeIndex = pageIndex.clamp(0, pageOffsets.length - 1);

    return pageOffsets[safeIndex];
  }

  double extentForPage(int pageIndex) {
    if (pageExtents.isEmpty) {
      return 0;
    }

    final int safeIndex = pageIndex.clamp(0, pageExtents.length - 1);

    return pageExtents[safeIndex];
  }

  int pageForOffset(double offset) {
    if (pageOffsets.isEmpty) {
      return 0;
    }

    int low = 0;
    int high = pageOffsets.length - 1;

    while (low <= high) {
      final int middle = low + ((high - low) >> 1);

      final double start = pageOffsets[middle];

      final double end = start + pageExtents[middle];

      if (offset < start) {
        high = middle - 1;
      } else if (offset >= end) {
        low = middle + 1;
      } else {
        return middle;
      }
    }

    return low.clamp(0, pageOffsets.length - 1);
  }

  static NativePdfLayoutMetrics calculate({
    required List<NativePdfPageSize> pageSizes,
    required double viewportWidth,
    required double horizontalPadding,
    required double pageSpacing,
    required double verticalPadding,
  }) {
    if (pageSizes.isEmpty || viewportWidth <= 0) {
      return NativePdfLayoutMetrics.empty();
    }

    final double availableWidth = (viewportWidth - horizontalPadding).clamp(
      1.0,
      double.infinity,
    );

    final List<double> extents = <double>[];

    final List<double> offsets = <double>[];

    double currentOffset = verticalPadding;

    for (final NativePdfPageSize size in pageSizes) {
      offsets.add(currentOffset);

      final double aspectRatio = size.aspectRatio;

      final double pageHeight = aspectRatio > 0
          ? availableWidth / aspectRatio
          : availableWidth * 1.414;

      final double extent = pageHeight + pageSpacing;

      extents.add(extent);

      currentOffset += extent;
    }

    currentOffset += verticalPadding;

    return NativePdfLayoutMetrics(
      pageExtents: List<double>.unmodifiable(extents),
      pageOffsets: List<double>.unmodifiable(offsets),
      totalExtent: currentOffset,
      viewportWidth: viewportWidth,
    );
  }
}
