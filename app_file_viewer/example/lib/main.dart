import 'dart:io';

import 'package:app_file_viewer/app_file_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'App File Viewer Example',
      theme: ThemeData(colorSchemeSeed: Colors.blue, useMaterial3: true),
      home: const ExampleHomePage(),
    );
  }
}

class ExampleHomePage extends StatelessWidget {
  const ExampleHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('App File Viewer')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _ExampleTile(
            title: 'Network PDF',
            subtitle: 'Test PDF from public URL',
            icon: Icons.picture_as_pdf_outlined,
            onTap: () {
              _openViewer(
                context,
                title: 'Network PDF',
                source: const AppFileSource.network(
                  'https://www.w3.org/WAI/ER/tests/'
                  'xhtml/testfiles/resources/pdf/'
                  'dummy.pdf',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Network Image',
            subtitle: 'Test image from public URL',
            icon: Icons.image_outlined,
            onTap: () {
              _openViewer(
                context,
                title: 'Network Image',
                source: const AppFileSource.network(
                  'https://picsum.photos/'
                  '1200/1800.jpg',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Network CSV',
            subtitle: 'Test CSV from public URL',
            icon: Icons.table_chart_outlined,
            onTap: () {
              _openViewer(
                context,
                title: 'Network CSV',
                source: const AppFileSource.network(
                  'https://raw.githubusercontent.com/'
                  'datablist/sample-csv-files/'
                  'main/files/organizations/'
                  'organizations-100.csv',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Network XLSX',
            subtitle: 'Test Excel XLSX file',
            icon: Icons.grid_on_outlined,
            onTap: () {
              _openViewer(
                context,
                title: 'Network XLSX',
                source: const AppFileSource.network(
                  'https://github.com/'
                  'SheetJS/test_files/raw/master/'
                  'xlsx/2011/small.xlsx',
                ),
              );
            },
          ),

          const Divider(height: 32),

          _ExampleTile(
            title: 'Local PDF File',
            subtitle: 'Asset → temporary File → viewer',
            icon: Icons.file_present_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.pdf',
                fileName: 'sample.pdf',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Local PDF File',
                source: AppFileSource.file(file),
              );
            },
          ),

          _ExampleTile(
            title: 'Local Image File',
            subtitle: 'Asset → temporary File → viewer',
            icon: Icons.photo_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.jpeg',
                fileName: 'sample.jpg',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Local Image File',
                source: AppFileSource.file(file),
              );
            },
          ),

          _ExampleTile(
            title: 'Local CSV File',
            subtitle: 'Asset → temporary File → viewer',
            icon: Icons.table_rows_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.csv',
                fileName: 'sample.csv',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Local CSV File',
                source: AppFileSource.file(file),
              );
            },
          ),

          _ExampleTile(
            title: 'Local XLSX File',
            subtitle: 'Asset → temporary File → viewer',
            icon: Icons.dataset_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.xlsx',
                fileName: 'sample.xlsx',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Local XLSX File',
                source: AppFileSource.file(file),
              );
            },
          ),

          const Divider(height: 32),

          _ExampleTile(
            title: 'Path PDF',
            subtitle: 'Test AppFileSource.path()',
            icon: Icons.route_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.pdf',
                fileName: 'path_sample.pdf',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Path PDF',
                source: AppFileSource.path(file.path),
              );
            },
          ),

          _ExampleTile(
            title: 'Path XLSX',
            subtitle: 'Test spreadsheet using file path',
            icon: Icons.folder_open_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.xlsx',
                fileName: 'path_sample.xlsx',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Path XLSX',
                source: AppFileSource.path(file.path),
              );
            },
          ),

          const Divider(height: 32),

          _ExampleTile(
            title: 'Memory Image',
            subtitle: 'Uint8List → viewer',
            icon: Icons.memory_outlined,
            onTap: () async {
              final Uint8List bytes = await _loadAssetBytes(
                'assets/sample.jpeg',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Memory Image',
                source: AppFileSource.memory(
                  bytes,
                  fileName: 'memory_image.jpg',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Memory PDF',
            subtitle: 'Uint8List PDF → viewer',
            icon: Icons.memory_outlined,
            onTap: () async {
              final Uint8List bytes = await _loadAssetBytes(
                'assets/sample.pdf',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Memory PDF',
                source: AppFileSource.memory(
                  bytes,
                  fileName: 'memory_document.pdf',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Memory CSV',
            subtitle: 'Uint8List CSV → viewer',
            icon: Icons.memory_outlined,
            onTap: () async {
              final Uint8List bytes = await _loadAssetBytes(
                'assets/sample.csv',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Memory CSV',
                source: AppFileSource.memory(
                  bytes,
                  fileName: 'memory_data.csv',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Memory XLSX',
            subtitle: 'Uint8List XLSX → viewer',
            icon: Icons.memory_outlined,
            onTap: () async {
              final Uint8List bytes = await _loadAssetBytes(
                'assets/sample.xlsx',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Memory XLSX',
                source: AppFileSource.memory(
                  bytes,
                  fileName: 'memory_sheet.xlsx',
                ),
              );
            },
          ),

          const Divider(height: 32),

          _ExampleTile(
            title: 'Authenticated Network File',
            subtitle: 'Authorization headers',
            icon: Icons.lock_outline,
            onTap: () {
              _openViewer(
                context,
                title: 'Authenticated File',
                source: const AppFileSource.network(
                  'https://your-api.com/'
                  'files/report.pdf',
                  headers: <String, String>{
                    'Authorization': 'Bearer YOUR_TOKEN',
                    'Accept': 'application/pdf',
                  },
                  cacheKey: 'employee-report',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Custom Image Config',
            subtitle: 'Zoom, pan, double tap',
            icon: Icons.zoom_in_outlined,
            onTap: () {
              _openViewer(
                context,
                title: 'Custom Image',
                source: const AppFileSource.network(
                  'https://picsum.photos/'
                  '1600/2200.jpg',
                ),
                config: const AppFileConfig(
                  image: AppImageConfig(
                    fit: BoxFit.contain,
                    backgroundColor: Colors.black,
                    enableZoom: true,
                    enablePan: true,
                    enableDoubleTapZoom: true,
                    minScale: 1,
                    maxScale: 8,
                    doubleTapScale: 3,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Custom Spreadsheet Config',
            subtitle: 'Dynamic rows + pagination',
            icon: Icons.tune_outlined,
            onTap: () async {
              final File file = await _copyAssetToTempFile(
                assetPath: 'assets/sample.xlsx',
                fileName: 'custom_sample.xlsx',
              );

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Custom Spreadsheet',
                source: AppFileSource.file(file),
                config: const AppFileConfig(
                  spreadsheet: AppSpreadsheetConfig(
                    firstRowIsHeader: true,
                    showRowNumbers: true,
                    enableSheetSelector: true,
                    enablePagination: true,
                    rowsPerPage: 25,
                    rowsPerPageOptions: <int>[25, 50, 100, 200],
                    showScrollbar: true,

                    // Your new behavior:
                    wrapCellText: true,

                    // Use null/unlimited only if
                    // your current API supports it.
                    // Otherwise keep a high value.
                    maxCellLines: 10,
                  ),
                ),
              );
            },
          ),

          const Divider(height: 32),

          _ExampleTile(
            title: 'Invalid Network URL',
            subtitle: 'Test error UI and retry',
            icon: Icons.error_outline,
            onTap: () {
              _openViewer(
                context,
                title: 'Error Test',
                source: const AppFileSource.network(
                  'https://invalid.example/'
                  'missing.pdf',
                ),
              );
            },
          ),

          _ExampleTile(
            title: 'Unsupported File',
            subtitle: 'Test unsupported type',
            icon: Icons.block_outlined,
            onTap: () async {
              final Directory directory = await getTemporaryDirectory();

              final File file = File(
                '${directory.path}/'
                'unsupported.txt',
              );

              await file.writeAsString('Unsupported file example', flush: true);

              if (!context.mounted) {
                return;
              }

              _openViewer(
                context,
                title: 'Unsupported File',
                source: AppFileSource.file(file),
              );
            },
          ),
        ],
      ),
    );
  }

  static void _openViewer(
    BuildContext context, {
    required String title,
    required AppFileSource source,
    AppFileConfig config = const AppFileConfig(),
  }) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) {
          return ViewerPage(title: title, source: source, config: config);
        },
      ),
    );
  }

  static Future<File> _copyAssetToTempFile({
    required String assetPath,
    required String fileName,
  }) async {
    final ByteData data = await rootBundle.load(assetPath);

    final Directory directory = await getTemporaryDirectory();

    final File file = File('${directory.path}/$fileName');

    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );

    return file;
  }

  static Future<Uint8List> _loadAssetBytes(String assetPath) async {
    final ByteData data = await rootBundle.load(assetPath);

    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }
}

class ViewerPage extends StatelessWidget {
  const ViewerPage({
    super.key,
    required this.title,
    required this.source,
    required this.config,
  });

  final String title;
  final AppFileSource source;
  final AppFileConfig config;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: AppFileViewer(
        source: source,
        config: config,

        onResolved: (file) {
          debugPrint(
            'Resolved file: '
            '${file.fileName}',
          );

          debugPrint('Type: ${file.type.name}');

          debugPrint('Path: ${file.file.path}');

          debugPrint('Size: ${file.sizeBytes}');
        },

        onDownloadProgress: (int receivedBytes, int? totalBytes) {
          debugPrint(
            'Download: '
            '$receivedBytes / '
            '$totalBytes',
          );
        },

        onError: (Object error) {
          debugPrint('Viewer error: $error');
        },
      ),
    );
  }
}

class _ExampleTile extends StatelessWidget {
  const _ExampleTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
