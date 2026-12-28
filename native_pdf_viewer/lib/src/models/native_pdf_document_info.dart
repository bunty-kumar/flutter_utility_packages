class NativePdfDocumentInfo {
  const NativePdfDocumentInfo({
    required this.documentId,
    required this.pageCount,
  });

  final String documentId;
  final int pageCount;

  factory NativePdfDocumentInfo.fromMap(Map<Object?, Object?> map) {
    final Object? documentId = map['documentId'];
    final Object? pageCount = map['pageCount'];

    if (documentId is! String || documentId.isEmpty) {
      throw const FormatException('Invalid native PDF document ID.');
    }

    if (pageCount is! num || pageCount.toInt() <= 0) {
      throw const FormatException('Invalid native PDF page count.');
    }

    return NativePdfDocumentInfo(
      documentId: documentId,
      pageCount: pageCount.toInt(),
    );
  }
}
