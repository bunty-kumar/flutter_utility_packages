enum AppFileType { pdf, image, csv, xlsx }

extension AppFileTypeX on AppFileType {
  bool get isSpreadsheet => this == AppFileType.csv || this == AppFileType.xlsx;

  String get displayName {
    return switch (this) {
      AppFileType.pdf => 'PDF',
      AppFileType.image => 'Image',
      AppFileType.csv => 'CSV',
      AppFileType.xlsx => 'Excel',
    };
  }
}
