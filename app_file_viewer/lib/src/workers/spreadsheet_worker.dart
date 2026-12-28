import 'dart:async';
import 'dart:isolate';

import '../models/app_file_config.dart';
import '../models/app_file_type.dart';
import '../models/spreadsheet_data.dart';
import '../parsers/csv_parser.dart';
import '../parsers/xlsx_parser.dart';

class SpreadsheetWorker {
  SpreadsheetWorker();

  Isolate? _activeIsolate;

  Completer<SpreadsheetData>? _activeCompleter;

  int _generation = 0;

  bool _disposed = false;

  bool get isRunning => _activeIsolate != null;

  Future<SpreadsheetData> parse({
    required String filePath,
    required AppFileType fileType,
    required AppSpreadsheetConfig config,
  }) async {
    _ensureNotDisposed();

    if (!fileType.isSpreadsheet) {
      throw SpreadsheetWorkerException(
        'Unsupported spreadsheet type: '
        '${fileType.name}',
      );
    }

    await cancel();

    _ensureNotDisposed();

    final int generation = ++_generation;

    final ReceivePort resultPort = ReceivePort();

    final ReceivePort errorPort = ReceivePort();

    final ReceivePort exitPort = ReceivePort();

    final Completer<SpreadsheetData> completer = Completer<SpreadsheetData>();

    _activeCompleter = completer;

    StreamSubscription<dynamic>? resultSubscription;

    StreamSubscription<dynamic>? errorSubscription;

    StreamSubscription<dynamic>? exitSubscription;

    bool resultReceived = false;

    void completeSuccess(SpreadsheetData data) {
      if (completer.isCompleted) {
        return;
      }

      resultReceived = true;

      completer.complete(data);
    }

    void completeError(Object error, [StackTrace? stackTrace]) {
      if (completer.isCompleted) {
        return;
      }

      resultReceived = true;

      completer.completeError(error, stackTrace ?? StackTrace.current);
    }

    try {
      resultSubscription = resultPort.listen((dynamic message) {
        if (generation != _generation || completer.isCompleted) {
          return;
        }

        if (message is! Map) {
          completeError(
            const SpreadsheetWorkerException(
              'Worker returned an invalid response.',
            ),
          );
          return;
        }

        final Map<Object?, Object?> response = Map<Object?, Object?>.from(
          message,
        );

        if (response['success'] == true) {
          try {
            final SpreadsheetData data = _decodeSpreadsheetData(
              response['data'],
            );

            completeSuccess(data);
          } catch (error, stackTrace) {
            completeError(error, stackTrace);
          }

          return;
        }

        final String errorMessage =
            response['error']?.toString() ??
            'Unknown spreadsheet '
                'worker error.';

        final String? remoteStack = response['stackTrace']?.toString();

        completeError(
          SpreadsheetWorkerException(errorMessage),
          remoteStack == null || remoteStack.isEmpty
              ? null
              : StackTrace.fromString(remoteStack),
        );
      });

      errorSubscription = errorPort.listen((dynamic message) {
        if (generation != _generation || completer.isCompleted) {
          return;
        }

        String errorMessage = 'Spreadsheet isolate failed.';

        StackTrace? stackTrace;

        if (message is List && message.isNotEmpty) {
          errorMessage = message.first.toString();

          if (message.length > 1) {
            stackTrace = StackTrace.fromString(message[1].toString());
          }
        } else if (message != null) {
          errorMessage = message.toString();
        }

        completeError(SpreadsheetWorkerException(errorMessage), stackTrace);
      });

      exitSubscription = exitPort.listen((dynamic _) {
        if (generation != _generation ||
            completer.isCompleted ||
            resultReceived) {
          return;
        }

        completeError(
          const SpreadsheetWorkerException(
            'Spreadsheet worker exited '
            'before returning a result.',
          ),
        );
      });

      final Isolate isolate = await Isolate.spawn<Map<String, Object?>>(
        _spreadsheetWorkerEntryPoint,
        <String, Object?>{
          'sendPort': resultPort.sendPort,
          'filePath': filePath,
          'fileType': fileType.name,
          'maxRows': config.maxRows,
          'maxColumns': config.maxColumns,
          'maxCellCharacters': config.maxCellCharacters,
        },
        onError: errorPort.sendPort,
        onExit: exitPort.sendPort,
        errorsAreFatal: true,
        debugName:
            'app_file_viewer_'
            'spreadsheet_worker',
      );

      if (_disposed || generation != _generation) {
        isolate.kill(priority: Isolate.immediate);

        if (!completer.isCompleted) {
          completer.completeError(const SpreadsheetWorkerCancelledException());
        }
      } else {
        _activeIsolate = isolate;
      }

      return await completer.future;
    } finally {
      await resultSubscription?.cancel();

      await errorSubscription?.cancel();

      await exitSubscription?.cancel();

      resultPort.close();
      errorPort.close();
      exitPort.close();

      if (generation == _generation) {
        _activeIsolate?.kill(priority: Isolate.immediate);

        _activeIsolate = null;

        if (identical(_activeCompleter, completer)) {
          _activeCompleter = null;
        }
      }
    }
  }

  Future<void> cancel() async {
    _generation++;

    final Isolate? isolate = _activeIsolate;

    _activeIsolate = null;

    isolate?.kill(priority: Isolate.immediate);

    final Completer<SpreadsheetData>? completer = _activeCompleter;

    _activeCompleter = null;

    if (completer != null && !completer.isCompleted) {
      completer.completeError(const SpreadsheetWorkerCancelledException());
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError(
        'SpreadsheetWorker has been '
        'disposed.',
      );
    }
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }

    _disposed = true;

    await cancel();
  }
}

@pragma('vm:entry-point')
Future<void> _spreadsheetWorkerEntryPoint(Map<String, Object?> request) async {
  final SendPort sendPort = request['sendPort']! as SendPort;

  try {
    final String filePath = request['filePath']! as String;

    final String fileTypeName = request['fileType']! as String;

    final int maxRows = request['maxRows']! as int;

    final int maxColumns = request['maxColumns']! as int;

    final int maxCellCharacters = request['maxCellCharacters']! as int;

    final AppFileType fileType = AppFileType.values.firstWhere(
      (AppFileType type) => type.name == fileTypeName,
    );

    final SpreadsheetData data;

    switch (fileType) {
      case AppFileType.csv:
        data = await CsvParser.parseFile(
          filePath: filePath,
          maxRows: maxRows,
          maxColumns: maxColumns,
          maxCellCharacters: maxCellCharacters,
        );

      case AppFileType.xlsx:
        data = await XlsxParser.parseFile(
          filePath: filePath,
          maxRows: maxRows,
          maxColumns: maxColumns,
          maxCellCharacters: maxCellCharacters,
        );

      case AppFileType.pdf:
      case AppFileType.image:
        throw SpreadsheetWorkerException(
          'Unsupported spreadsheet type: '
          '${fileType.name}',
        );
    }

    sendPort.send(<String, Object?>{
      'success': true,
      'data': _encodeSpreadsheetData(data),
    });
  } catch (error, stackTrace) {
    sendPort.send(<String, Object?>{
      'success': false,
      'error': error.toString(),
      'stackTrace': stackTrace.toString(),
    });
  }
}

Map<String, Object?> _encodeSpreadsheetData(SpreadsheetData data) {
  return <String, Object?>{
    'sheets': data.sheets
        .map(
          (SpreadsheetSheet sheet) => <String, Object?>{
            'name': sheet.name,
            'rows': sheet.rows,
            'columnCount': sheet.columnCount,
            'isTruncated': sheet.isTruncated,
          },
        )
        .toList(growable: false),
  };
}

SpreadsheetData _decodeSpreadsheetData(Object? raw) {
  if (raw is! Map) {
    throw const SpreadsheetWorkerException('Invalid spreadsheet data.');
  }

  final Object? rawSheets = raw['sheets'];

  if (rawSheets is! List) {
    throw const SpreadsheetWorkerException('Invalid spreadsheet sheets.');
  }

  final List<SpreadsheetSheet> sheets = <SpreadsheetSheet>[];

  for (final Object? rawSheet in rawSheets) {
    if (rawSheet is! Map) {
      continue;
    }

    final Object? rawRows = rawSheet['rows'];

    final List<List<String>> rows = <List<String>>[];

    if (rawRows is List) {
      for (final Object? rawRow in rawRows) {
        if (rawRow is! List) {
          continue;
        }

        rows.add(
          List<String>.unmodifiable(
            rawRow.map((Object? value) => value?.toString() ?? ''),
          ),
        );
      }
    }

    sheets.add(
      SpreadsheetSheet(
        name: rawSheet['name']?.toString() ?? 'Sheet',
        rows: List<List<String>>.unmodifiable(rows),
        columnCount: rawSheet['columnCount'] is int
            ? rawSheet['columnCount'] as int
            : 0,
        isTruncated: rawSheet['isTruncated'] == true,
      ),
    );
  }

  return SpreadsheetData(sheets: List<SpreadsheetSheet>.unmodifiable(sheets));
}

class SpreadsheetWorkerException implements Exception {
  const SpreadsheetWorkerException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SpreadsheetWorkerCancelledException extends SpreadsheetWorkerException {
  const SpreadsheetWorkerCancelledException()
    : super(
        'Spreadsheet processing '
        'was cancelled.',
      );
}
