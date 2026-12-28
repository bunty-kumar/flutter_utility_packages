class NativePdfPageSize {
  const NativePdfPageSize({required this.width, required this.height});

  final double width;
  final double height;

  double get aspectRatio {
    if (width <= 0 || height <= 0) {
      return 1;
    }

    return width / height;
  }

  factory NativePdfPageSize.fromMap(Map<Object?, Object?> map) {
    final Object? width = map['width'];
    final Object? height = map['height'];

    if (width is! num ||
        height is! num ||
        width.toDouble() <= 0 ||
        height.toDouble() <= 0) {
      throw const FormatException('Invalid PDF page dimensions.');
    }

    return NativePdfPageSize(
      width: width.toDouble(),
      height: height.toDouble(),
    );
  }
}
