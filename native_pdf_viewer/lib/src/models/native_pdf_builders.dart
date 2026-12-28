import 'package:flutter/material.dart';

typedef NativePdfLoadingBuilder = Widget Function(BuildContext context);

typedef NativePdfErrorBuilder =
    Widget Function(BuildContext context, Object error, VoidCallback retry);

typedef NativePdfPageLoadingBuilder =
    Widget Function(BuildContext context, int pageIndex);

typedef NativePdfPageErrorBuilder =
    Widget Function(
      BuildContext context,
      int pageIndex,
      Object error,
      VoidCallback retry,
    );

typedef NativePdfPageIndicatorBuilder =
    Widget Function(BuildContext context, int currentPage, int totalPages);
