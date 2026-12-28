import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SecurePinStorage {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const String _pinKey = 'easy_biometric_auth_custom_pin_hash';
  static const String _hasPinFlag = 'easy_biometric_auth_has_custom_pin';

  /// Hash the PIN before storing so plaintext is never exposed
  static String _hashPin(String pin) {
    final bytes = utf8.encode('salt_easy_bio_$pin');
    return sha256.convert(bytes).toString();
  }

  /// Check whether the user has set up an in-app PIN
  static Future<bool> hasCustomPin() async {
    final prefs = await SharedPreferences.getInstance();
    final bool? flag = prefs.getBool(_hasPinFlag);
    if (flag != true) return false;

    final storedHash = await _storage.read(key: _pinKey);
    return storedHash != null && storedHash.isNotEmpty;
  }

  /// Register or update custom PIN
  static Future<void> saveCustomPin(String pin) async {
    final hash = _hashPin(pin);
    await _storage.write(key: _pinKey, value: hash);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hasPinFlag, true);
  }

  /// Verify entered PIN against stored hash
  static Future<bool> verifyCustomPin(String enteredPin) async {
    final storedHash = await _storage.read(key: _pinKey);
    if (storedHash == null) return false;
    final enteredHash = _hashPin(enteredPin);
    return storedHash == enteredHash;
  }

  /// Remove custom PIN
  static Future<void> clearCustomPin() async {
    await _storage.delete(key: _pinKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_hasPinFlag);
  }
}
