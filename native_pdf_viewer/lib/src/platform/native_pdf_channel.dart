import 'dart:typed_data';

import 'package:flutter/services.dart';

import '../models/native_pdf_document_info.dart';
import '../models/native_pdf_page_size.dart';

class NativePdfException implements Exception {
  const NativePdfException({required this.message, this.code, this.details});

  final String message;
  final String? code;
  final Object? details;

  @override
  String toString() {
    return message;
  }
}

class NativePdfChannel {
  NativePdfChannel._();

  static const MethodChannel _channel = MethodChannel(
    'com.bunty.native_pdf_viewer/channel',
  );

  static Future<NativePdfDocumentInfo> openDocument(String filePath) async {
    try {
      final Map<Object?, Object?>? result = await _channel
          .invokeMapMethod<Object?, Object?>('openDocument', <String, Object?>{
            'filePath': filePath,
          });

      if (result == null) {
        throw const NativePdfException(
          message: 'Native PDF renderer returned no document information.',
        );
      }

      return NativePdfDocumentInfo.fromMap(result);
    } on PlatformException catch (error) {
      throw NativePdfException(
        code: error.code,
        message: error.message ?? 'Unable to open PDF document.',
        details: error.details,
      );
    }
  }

  static Future<NativePdfPageSize> getPageSize({
    required String documentId,
    required int pageIndex,
  }) async {
    try {
      final Map<Object?, Object?>? result = await _channel
          .invokeMapMethod<Object?, Object?>('getPageSize', <String, Object?>{
            'documentId': documentId,
            'pageIndex': pageIndex,
          });

      if (result == null) {
        throw const NativePdfException(
          message: 'Native PDF renderer returned no page size.',
        );
      }

      return NativePdfPageSize.fromMap(result);
    } on PlatformException catch (error) {
      throw NativePdfException(
        code: error.code,
        message: error.message ?? 'Unable to read PDF page size.',
        details: error.details,
      );
    }
  }

  static Future<Uint8List> renderPage({
    required String documentId,
    required int pageIndex,
    required int targetWidth,
  }) async {
    try {
      final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
        'renderPage',
        <String, Object?>{
          'documentId': documentId,
          'pageIndex': pageIndex,
          'targetWidth': targetWidth,
        },
      );

      if (bytes == null || bytes.isEmpty) {
        throw const NativePdfException(
          message: 'Native renderer returned empty page data.',
        );
      }

      return bytes;
    } on PlatformException catch (error) {
      throw NativePdfException(
        code: error.code,
        message: error.message ?? 'Unable to render PDF page.',
        details: error.details,
      );
    }
  }

  static Future<void> closeDocument(String documentId) async {
    try {
      await _channel.invokeMethod<void>('closeDocument', <String, Object?>{
        'documentId': documentId,
      });
    } on PlatformException {
      // Cleanup failure must not crash app.
    }
  }
}
