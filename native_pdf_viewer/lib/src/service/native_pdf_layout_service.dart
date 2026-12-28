import '../models/native_pdf_layout_metrics.dart';
import '../models/native_pdf_page_size.dart';
import '../platform/native_pdf_channel.dart';

abstract final class NativePdfLayoutService {
  static const int _maximumConcurrency = 4;

  static Future<List<NativePdfPageSize>> loadPageSizes({
    required String documentId,
    required int pageCount,
  }) async {
    if (pageCount <= 0) {
      return const <NativePdfPageSize>[];
    }

    final List<NativePdfPageSize?> results = List<NativePdfPageSize?>.filled(
      pageCount,
      null,
    );

    int nextIndex = 0;

    Future<void> worker() async {
      while (true) {
        final int pageIndex;

        if (nextIndex >= pageCount) {
          return;
        }

        pageIndex = nextIndex;
        nextIndex++;

        results[pageIndex] = await NativePdfChannel.getPageSize(
          documentId: documentId,
          pageIndex: pageIndex,
        );
      }
    }

    final int workerCount = pageCount < _maximumConcurrency
        ? pageCount
        : _maximumConcurrency;

    await Future.wait(
      List<Future<void>>.generate(workerCount, (_) => worker()),
    );

    return results.cast<NativePdfPageSize>();
  }

  static NativePdfLayoutMetrics calculateMetrics({
    required List<NativePdfPageSize> pageSizes,
    required double viewportWidth,
    required double pageSpacing,
  }) {
    return NativePdfLayoutMetrics.calculate(
      pageSizes: pageSizes,
      viewportWidth: viewportWidth,
      horizontalPadding: 16,
      pageSpacing: pageSpacing,
      verticalPadding: pageSpacing,
    );
  }
}
