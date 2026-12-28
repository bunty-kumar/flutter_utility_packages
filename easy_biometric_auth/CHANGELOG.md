## 1.0.0

* Initial stable production release.
* Added `EasyBiometricAuth.authenticate` with 1-line cross-platform integration.
* Priority 1: Native Fingerprint, Touch ID, and Face ID with `biometricOnly: true` enforcement.
* Priority 2: In-app 4-digit PIN fallback when biometrics are unavailable or on emulators.
* Added modern reactive `BiometricVerifySheet` modal with instant status updates and error shake animations.
* Added `PinSetupSheet` and `PinVerifySheet` with animated numeric keypad.
* Encrypted PIN storage using `flutter_secure_storage` with SHA-256 salting.
* Fully tested on physical Android and iOS devices.
