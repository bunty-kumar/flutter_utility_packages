import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:native_pdf_viewer/native_pdf_viewer.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Native PDF Viewer',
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
      appBar: AppBar(title: const Text('Native PDF Viewer Examples')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          _ExampleButton(
            title: 'Network PDF',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const NetworkPdfExample(),
                ),
              );
            },
          ),
          _ExampleButton(
            title: 'Authenticated PDF',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const AuthenticatedPdfExample(),
                ),
              );
            },
          ),
          _ExampleButton(
            title: 'Pick Local PDF',
            onTap: () async {
              final FilePickerResult? result = await FilePicker.pickFiles(
                type: FileType.custom,
                allowedExtensions: <String>['pdf'],
              );

              final String? path = result?.files.single.path;

              if (path == null || !context.mounted) {
                return;
              }

              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => LocalPdfExample(file: File(path)),
                ),
              );
            },
          ),
          _ExampleButton(
            title: 'Controller Example',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const ControllerPdfExample(),
                ),
              );
            },
          ),
          _ExampleButton(
            title: 'Custom UI Example',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const CustomUiPdfExample(),
                ),
              );
            },
          ),
          _ExampleButton(
            title: 'Memory Bytes Example',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const MemoryPdfExample(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class NetworkPdfExample extends StatelessWidget {
  const NetworkPdfExample({super.key});

  @override
  Widget build(BuildContext context) {
    var samplePdfUrl = "https://pdfobject.com/pdf/sample.pdf";
    return Scaffold(
      appBar: AppBar(title: const Text('Network PDF')),
      body: NativePdfView.network(
        samplePdfUrl,
        onDocumentLoaded: (NativePdfDocumentInfo document) {
          debugPrint('Loaded ${document.pageCount} pages');
        },
        onPageChanged: (int pageIndex) {
          debugPrint('Page ${pageIndex + 1}');
        },
        onError: (Object error) {
          debugPrint('PDF error: $error');
        },
      ),
    );
  }
}

class AuthenticatedPdfExample extends StatelessWidget {
  const AuthenticatedPdfExample({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Authenticated PDF')),
      body: NativePdfView.network(
        'https://api.example.com/hr/policy.pdf',
        headers: const <String, String>{
          'Authorization': 'Bearer YOUR_TOKEN',
          'X-Tenant-Id': 'COMPANY_001',
        },
      ),
    );
  }
}

class LocalPdfExample extends StatelessWidget {
  const LocalPdfExample({super.key, required this.file});

  final File file;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Local PDF')),
      body: NativePdfView.file(file),
    );
  }
}

class ControllerPdfExample extends StatefulWidget {
  const ControllerPdfExample({super.key});

  @override
  State<ControllerPdfExample> createState() => _ControllerPdfExampleState();
}

class _ControllerPdfExampleState extends State<ControllerPdfExample> {
  late final NativePdfController _controller;

  @override
  void initState() {
    super.initState();

    _controller = NativePdfController();
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PDF Controller'),
        actions: <Widget>[
          IconButton(
            onPressed: _controller.zoomOut,
            icon: const Icon(Icons.zoom_out),
          ),
          IconButton(
            onPressed: _controller.resetZoom,
            icon: const Icon(Icons.center_focus_strong),
          ),
          IconButton(
            onPressed: _controller.zoomIn,
            icon: const Icon(Icons.zoom_in),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: NativePdfView.network(
              'https://example.com/document.pdf',
              controller: _controller,
              config: const NativePdfViewConfig(initialPage: 0, maxScale: 5),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _controller.previousPage,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Previous'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  ValueListenableBuilder<int>(
                    valueListenable: _controller.currentPage,
                    builder: (BuildContext context, int page, Widget? child) {
                      return Text(
                        '${page + 1} / '
                        '${_controller.pageCount}',
                      );
                    },
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _controller.nextPage,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class CustomUiPdfExample extends StatelessWidget {
  const CustomUiPdfExample({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Custom PDF UI')),
      body: NativePdfView.network(
        'https://example.com/document.pdf',

        config: const NativePdfViewConfig(
          backgroundColor: Color(0xFF101010),

          pageSpacing: 20,

          maxCachedPages: 10,

          maxRenderWidth: 2000,

          minScale: 1,

          maxScale: 5,

          doubleTapScale: 3,

          indicatorPosition: NativePdfIndicatorPosition.bottomCenter,
        ),

        loadingBuilder: (BuildContext context) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                CircularProgressIndicator(),
                SizedBox(height: 16),
                Text('Preparing document...'),
              ],
            ),
          );
        },

        errorBuilder: (BuildContext context, Object error, VoidCallback retry) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Icon(Icons.error_outline, size: 56),
                  const SizedBox(height: 16),
                  Text('$error', textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: retry,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          );
        },

        pageIndicatorBuilder:
            (BuildContext context, int currentPage, int totalPages) {
              return DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.blue,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    '$currentPage of $totalPages',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              );
            },
      ),
    );
  }
}

class MemoryPdfExample extends StatefulWidget {
  const MemoryPdfExample({super.key});

  @override
  State<MemoryPdfExample> createState() => _MemoryPdfExampleState();
}

class _MemoryPdfExampleState extends State<MemoryPdfExample> {
  late final Future<Uint8List> _bytesFuture;

  @override
  void initState() {
    super.initState();

    _bytesFuture = _loadBytes();
  }

  Future<Uint8List> _loadBytes() async {
    final ByteData data = await rootBundle.load('assets/sample.pdf');

    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memory PDF')),
      body: FutureBuilder<Uint8List>(
        future: _bytesFuture,
        builder: (BuildContext context, AsyncSnapshot<Uint8List> snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('${snapshot.error}'));
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return NativePdfView.memory(
            snapshot.requireData,
            cacheKey: 'sample-pdf-v1',
          );
        },
      ),
    );
  }
}

class _ExampleButton extends StatelessWidget {
  const _ExampleButton({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FilledButton.tonal(
        onPressed: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: Text(title)),
      ),
    );
  }
}
