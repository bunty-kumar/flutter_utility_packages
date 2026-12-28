import 'package:path/path.dart' as p;

import '../models/app_file_type.dart';

AppFileType? detectAppFileType(String value) {
  final Uri? uri = Uri.tryParse(value);

  final String normalizedPath =
      uri != null && uri.hasScheme && uri.path.isNotEmpty ? uri.path : value;

  final String extension = p.extension(normalizedPath).toLowerCase();

  return detectAppFileTypeFromExtension(extension);
}

AppFileType? detectAppFileTypeFromExtension(String extension) {
  final String normalized = extension.trim().toLowerCase();

  final String value = normalized.isEmpty
      ? ''
      : normalized.startsWith('.')
      ? normalized
      : '.$normalized';

  return switch (value) {
    '.pdf' => AppFileType.pdf,

    '.jpg' || '.jpeg' || '.png' || '.heic' || '.heif' => AppFileType.image,

    '.csv' => AppFileType.csv,

    '.xlsx' => AppFileType.xlsx,

    _ => null,
  };
}

AppFileType? detectAppFileTypeFromMime(String? mimeType) {
  if (mimeType == null || mimeType.trim().isEmpty) {
    return null;
  }

  final String normalized = mimeType.split(';').first.trim().toLowerCase();

  return switch (normalized) {
    'application/pdf' => AppFileType.pdf,

    'image/jpeg' ||
    'image/jpg' ||
    'image/png' ||
    'image/heic' ||
    'image/heif' => AppFileType.image,

    'text/csv' ||
    'application/csv' ||
    'text/comma-separated-values' => AppFileType.csv,

    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet' =>
      AppFileType.xlsx,

    _ => null,
  };
}

String extensionForAppFileType(AppFileType type, {String? mimeType}) {
  final String? normalizedMime = mimeType
      ?.split(';')
      .first
      .trim()
      .toLowerCase();

  return switch (type) {
    AppFileType.pdf => '.pdf',

    AppFileType.image => switch (normalizedMime) {
      'image/png' => '.png',
      'image/heic' => '.heic',
      'image/heif' => '.heif',
      _ => '.jpg',
    },

    AppFileType.csv => '.csv',

    AppFileType.xlsx => '.xlsx',
  };
}

bool isSupportedAppFile(String value) {
  return detectAppFileType(value) != null;
}
