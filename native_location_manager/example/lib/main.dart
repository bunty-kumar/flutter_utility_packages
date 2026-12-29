import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:native_location_manager/native_location_manager.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Native Location Manager Example',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const MainNavigationScreen(),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = const [
    FlutterNativeLocationScreen(),
    WebViewLocationScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.flutter_dash),
            label: 'Flutter UI',
          ),
          NavigationDestination(icon: Icon(Icons.web), label: 'WebView UI'),
        ],
      ),
    );
  }
}

/// 1. Simple Flutter Screen
class FlutterNativeLocationScreen extends StatefulWidget {
  const FlutterNativeLocationScreen({super.key});

  @override
  State<FlutterNativeLocationScreen> createState() =>
      _FlutterNativeLocationScreenState();
}

class _FlutterNativeLocationScreenState
    extends State<FlutterNativeLocationScreen> {
  bool _isLoading = false;
  LocationResult? _locationResult;

  // Future<void> _fetchLocation() async {
  //   setState(() {
  //     _isLoading = true;
  //     _locationResult = null;
  //   });
  //
  //   final result = await NativeLocationManager.instance.ensureLocation();
  //
  //   if (!mounted) return;
  //   setState(() {
  //     _isLoading = false;
  //     _locationResult = result;
  //   });
  // }

  Future<void> _fetchLocation() async {
    setState(() {
      _isLoading = true;
    });

    final messenger = ScaffoldMessenger.of(context);

    try {
      final result = await NativeLocationManager.instance.ensureLocation();

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _locationResult = result;
      });

      if (result.success) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('📍 Location acquired successfully.'),
            behavior: SnackBarBehavior.floating,
          ),
        );

        // Continue with your business logic.
        return;
      }

      switch (result.failure) {
        case LocationFailure.permissionDenied:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Location permission was denied.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;

        case LocationFailure.permissionDeniedForever:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Please enable location permission from Settings.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;

        case LocationFailure.locationServiceDisabled:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Location Services are disabled.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;

        case LocationFailure.timeout:
          messenger.showSnackBar(
            const SnackBar(
              content: Text(
                'Unable to determine your location. Please try again.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;

        case LocationFailure.locationUnavailable:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Current location is unavailable.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          break;

        default:
          messenger.showSnackBar(
            const SnackBar(
              content: Text('Unable to fetch your location.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      messenger.showSnackBar(
        const SnackBar(
          content: Text('Something went wrong.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Flutter Native Location'),
        centerTitle: true,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _fetchLocation,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.my_location),
                label: const Text(
                  'Get Current Location',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 32),
              if (_isLoading) ...[
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                const Text('Fetching location natively...'),
              ] else if (_locationResult != null) ...[
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Icon(
                              _locationResult!.success
                                  ? Icons.check_circle
                                  : Icons.error,
                              color: _locationResult!.success
                                  ? Colors.green
                                  : Colors.red,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _locationResult!.success ? 'Success' : 'Failure',
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),
                        if (_locationResult!.success) ...[
                          _infoRow('Latitude', '${_locationResult!.latitude}'),
                          _infoRow(
                            'Longitude',
                            '${_locationResult!.longitude}',
                          ),
                          _infoRow(
                            'Accuracy',
                            '${_locationResult!.accuracy} m',
                          ),
                        ] else ...[
                          _infoRow(
                            'Failure Reason',
                            _locationResult!.failure?.name ?? 'unknown',
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 14)),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

/// 2. Simple WebView Example
class WebViewLocationScreen extends StatefulWidget {
  const WebViewLocationScreen({super.key});

  @override
  State<WebViewLocationScreen> createState() => _WebViewLocationScreenState();
}

class _WebViewLocationScreenState extends State<WebViewLocationScreen> {
  late final WebViewController _controller;

  static const String _htmlContent = '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <style>
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      padding: 24px;
      background-color: #0f172a;
      color: #f8fafc;
      text-align: center;
      margin: 0;
    }
    h2 { margin-top: 0; font-size: 22px; }
    .card {
      background: #1e293b;
      padding: 20px;
      border-radius: 16px;
      box-shadow: 0 4px 12px rgba(0,0,0,0.3);
      margin-top: 24px;
      text-align: left;
    }
    button {
      background: linear-gradient(135deg, #3b82f6, #2563eb);
      color: white;
      border: none;
      padding: 16px 32px;
      font-size: 16px;
      font-weight: 600;
      border-radius: 12px;
      cursor: pointer;
      width: 100%;
      box-shadow: 0 4px 12px rgba(37, 99, 235, 0.4);
    }
    button:active { transform: scale(0.98); }
    .title { color: #94a3b8; font-size: 12px; text-transform: uppercase; letter-spacing: 1px; margin-bottom: 8px; }
    .result { font-size: 14px; font-family: monospace; color: #38bdf8; word-break: break-all; line-height: 1.6; }
  </style>
</head>
<body>
  <h2>WebView Attendance Demo</h2>
  <p style="color: #94a3b8; font-size: 14px;">JavaScript calls Flutter → Plugin returns Location JSON</p>
  <br>
  <button onclick="requestLocation()">Mark Attendance</button>
  <div class="card">
    <div class="title">JavaScript Log Output</div>
    <div id="output" class="result">Tap "Mark Attendance" button</div>
  </div>
  <script>
    function requestLocation() {
      document.getElementById('output').innerText = 'Requesting location via Flutter bridge...';
      if (window.NativeLocationBridge) {
        window.NativeLocationBridge.postMessage('ensureLocation');
      } else {
        document.getElementById('output').innerText = 'NativeLocationBridge not available';
      }
    }

    function onLocationResult(jsonString) {
      const res = JSON.parse(jsonString);
      if (res.success) {
        document.getElementById('output').innerHTML = 
          '<b>Status:</b> Success<br>' +
          '<b>Latitude:</b> ' + res.latitude + '<br>' +
          '<b>Longitude:</b> ' + res.longitude + '<br>' +
          '<b>Accuracy:</b> ' + res.accuracy + ' m';
      } else {
        document.getElementById('output').innerHTML = 
          '<b>Status:</b> Failed<br>' +
          '<b>Failure:</b> ' + res.failure;
      }
    }
  </script>
</body>
</html>
''';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'NativeLocationBridge',
        onMessageReceived: (JavaScriptMessage message) async {
          if (message.message == 'ensureLocation') {
            final result = await NativeLocationManager.instance
                .ensureLocation();
            final jsonString = jsonEncode(result.toMap());
            await _controller.runJavaScript("onLocationResult('$jsonString');");
          }
        },
      )
      ..loadHtmlString(_htmlContent);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebView Location Bridge'),
        centerTitle: true,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}
