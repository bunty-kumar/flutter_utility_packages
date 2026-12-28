# Easy Biometric Auth (`easy_biometric_auth`)

A reusable, plug-and-play Flutter package for **Biometric & PIN Authentication** with zero boilerplate.

Designed with a **hybrid two-tier fallback approach**:
1. **Priority 1 (Native Local Auth)**: If the device has biometrics (Fingerprint / Touch ID / Face ID) or device lock (Passcode / Pattern), it authenticates with native security.
2. **Priority 2 (In-App Custom PIN Fallback)**: If the device does **NOT** have biometrics or device lock configured (e.g. emulators or disabled lock screens):
   - **First Time**: Automatically presents a sleek, animated in-app PIN setup sheet to register a 4-digit PIN.
   - **Subsequent Times**: Automatically presents the in-app PIN verification sheet with numeric keypad, shake animation, and error handling.

---

## Installation

Add this package to any of your Flutter projects in `pubspec.yaml`:

```yaml
dependencies:
  easy_biometric_auth:
    path: /Users/urmilainternationalservice/Documents/flutter_packages/easy_biometric_auth
```

---

## Platform Requirements

### Android (`android/app/src/main/`)
1. **`MainActivity.kt`**: Must extend `FlutterFragmentActivity`:
   ```kotlin
   import io.flutter.embedding.android.FlutterFragmentActivity

   class MainActivity : FlutterFragmentActivity()
   ```
2. **`AndroidManifest.xml`**:
   ```xml
   <uses-permission android:name="android.permission.USE_BIOMETRIC"/>
   <uses-permission android:name="android.permission.USE_FINGERPRINT"/>
   ```

### iOS (`ios/Runner/Info.plist`)
Add the Face ID usage description:
```xml
<key>NSFaceIDUsageDescription</key>
<string>We need biometric authentication to unlock your app securely.</string>
```

---

## Ultra-Simple 1-Line Usage

To authenticate anywhere in your app:

```dart
import 'package:easy_biometric_auth/easy_biometric_auth.dart';

// Authenticate with 1 line of code:
final EasyAuthResult result = await EasyBiometricAuth.authenticate(
  context,
  title: 'Unlock App',
  localizedReason: 'Scan fingerprint or enter PIN to access',
);

if (result.isSuccess) {
  print('Authenticated via: ${result.method}'); 
  // method can be: AuthMethod.biometric, AuthMethod.deviceCredential, or AuthMethod.customPin
  Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => HomeScreen()));
} else if (result.isCanceled) {
  print('User canceled auth');
} else {
  print('Error: ${result.errorMessage}');
}
```

---

## Explicit Helper Methods

### 1. Register or Reset Custom PIN in Settings
```dart
// Explicitly prompt the user to set up a new 4-digit PIN
final result = await EasyBiometricAuth.registerCustomPin(context);
if (result.isSuccess) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('PIN successfully registered!')),
  );
}
```

### 2. Check Device Capabilities
```dart
// Check if hardware biometrics are enrolled
final BiometricAvailability status = await EasyBiometricAuth.checkBiometrics();

// Check if an in-app PIN is already created
final bool hasPin = await EasyBiometricAuth.hasCustomPin();
```

### 3. Clear In-App PIN on Logout
```dart
await EasyBiometricAuth.clearCustomPin();
```

---

## Included UI Components

The package provides pre-built, production-ready dark-themed modal sheets:
- `BiometricVerifySheet`: Real-time reactive sensor bottom sheet with pulse and error shake animations.
- `PinKeypadWidget`: Custom animated circular numeric keypad with tactile haptics.
- `PinSetupSheet`: 2-step setup (Create PIN -> Confirm PIN).
- `PinVerifySheet`: Fast 4-digit PIN verification with attempt counter and error feedback.
