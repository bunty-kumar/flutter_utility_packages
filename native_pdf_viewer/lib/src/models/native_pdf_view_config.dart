import 'package:flutter/material.dart';

import 'native_pdf_indicator_position.dart';

@immutable
class NativePdfViewConfig {
  const NativePdfViewConfig({
    this.backgroundColor = const Color(0xFFF2F2F2),
    this.pageSpacing = 12,
    this.horizontalPagePadding = 8,
    this.maxCachedPages = 8,
    this.maxRenderWidth = 1800,
    this.minScale = 1,
    this.maxScale = 4,
    this.doubleTapScale = 2.5,
    this.enablePinchZoom = true,
    this.enableDoubleTapZoom = true,
    this.showPageIndicator = true,
    this.indicatorPosition = NativePdfIndicatorPosition.topRight,
    this.indicatorMargin = const EdgeInsets.all(12),
    this.scrollDirection = Axis.vertical,
    this.scrollPhysics,
    this.cacheExtentMultiplier = 1.5,
    this.initialPage = 0,
  }) : assert(pageSpacing >= 0),
       assert(horizontalPagePadding >= 0),
       assert(maxCachedPages > 0),
       assert(maxRenderWidth >= 320),
       assert(minScale > 0),
       assert(maxScale >= minScale),
       assert(doubleTapScale >= minScale),
       assert(cacheExtentMultiplier >= 0),
       assert(initialPage >= 0);

  final Color backgroundColor;

  final double pageSpacing;
  final double horizontalPagePadding;

  final int maxCachedPages;
  final int maxRenderWidth;

  final double minScale;
  final double maxScale;
  final double doubleTapScale;

  final bool enablePinchZoom;
  final bool enableDoubleTapZoom;

  final bool showPageIndicator;

  final NativePdfIndicatorPosition indicatorPosition;

  final EdgeInsets indicatorMargin;

  final Axis scrollDirection;

  final ScrollPhysics? scrollPhysics;

  final double cacheExtentMultiplier;

  final int initialPage;

  NativePdfViewConfig copyWith({
    Color? backgroundColor,
    double? pageSpacing,
    double? horizontalPagePadding,
    int? maxCachedPages,
    int? maxRenderWidth,
    double? minScale,
    double? maxScale,
    double? doubleTapScale,
    bool? enablePinchZoom,
    bool? enableDoubleTapZoom,
    bool? showPageIndicator,
    NativePdfIndicatorPosition? indicatorPosition,
    EdgeInsets? indicatorMargin,
    Axis? scrollDirection,
    ScrollPhysics? scrollPhysics,
    double? cacheExtentMultiplier,
    int? initialPage,
  }) {
    return NativePdfViewConfig(
      backgroundColor: backgroundColor ?? this.backgroundColor,
      pageSpacing: pageSpacing ?? this.pageSpacing,
      horizontalPagePadding:
          horizontalPagePadding ?? this.horizontalPagePadding,
      maxCachedPages: maxCachedPages ?? this.maxCachedPages,
      maxRenderWidth: maxRenderWidth ?? this.maxRenderWidth,
      minScale: minScale ?? this.minScale,
      maxScale: maxScale ?? this.maxScale,
      doubleTapScale: doubleTapScale ?? this.doubleTapScale,
      enablePinchZoom: enablePinchZoom ?? this.enablePinchZoom,
      enableDoubleTapZoom: enableDoubleTapZoom ?? this.enableDoubleTapZoom,
      showPageIndicator: showPageIndicator ?? this.showPageIndicator,
      indicatorPosition: indicatorPosition ?? this.indicatorPosition,
      indicatorMargin: indicatorMargin ?? this.indicatorMargin,
      scrollDirection: scrollDirection ?? this.scrollDirection,
      scrollPhysics: scrollPhysics ?? this.scrollPhysics,
      cacheExtentMultiplier:
          cacheExtentMultiplier ?? this.cacheExtentMultiplier,
      initialPage: initialPage ?? this.initialPage,
    );
  }
}
