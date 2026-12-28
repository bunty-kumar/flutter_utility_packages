import 'package:flutter/material.dart';
import 'package:easy_biometric_auth/easy_biometric_auth.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EasyBiometricAuth Example',
      theme: ThemeData.dark(useMaterial3: true),
      home: const ExampleHomeScreen(),
    );
  }
}

class ExampleHomeScreen extends StatefulWidget {
  const ExampleHomeScreen({super.key});

  @override
  State<ExampleHomeScreen> createState() => _ExampleHomeScreenState();
}

class _ExampleHomeScreenState extends State<ExampleHomeScreen> {
  String _status = 'Not authenticated';

  Future<void> _handleAuth() async {
    final result = await EasyBiometricAuth.authenticate(
      context,
      title: 'Verify Fingerprint',
      localizedReason: 'Touch sensor or enter PIN to access',
      allowPinFallback: true,
    );

    setState(() {
      if (result.isSuccess) {
        _status = 'Authenticated via: ${result.method.name}';
      } else if (result.isCanceled) {
        _status = 'Authentication canceled by user';
      } else {
        _status = 'Failed: ${result.errorMessage}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('EasyBiometricAuth Demo')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.fingerprint, size: 80, color: Colors.indigoAccent),
              const SizedBox(height: 20),
              Text(
                _status,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(
                onPressed: _handleAuth,
                icon: const Icon(Icons.lock_open),
                label: const Text('Authenticate with 1 Line of Code'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
