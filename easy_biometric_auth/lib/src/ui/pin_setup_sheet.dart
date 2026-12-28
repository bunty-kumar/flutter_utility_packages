import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/auth_result.dart';
import '../models/auth_status.dart';
import '../services/secure_pin_storage.dart';
import 'pin_keypad_widget.dart';

class PinSetupSheet extends StatefulWidget {
  final String title;
  final String subtitle;

  const PinSetupSheet({
    super.key,
    this.title = 'Set Up Security PIN',
    this.subtitle = 'Create a 4-digit PIN to secure your app access',
  });

  static Future<EasyAuthResult> show(BuildContext context, {String? title, String? subtitle}) async {
    final result = await showModalBottomSheet<EasyAuthResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (context) => PinSetupSheet(
        title: title ?? 'Set Up Security PIN',
        subtitle: subtitle ?? 'Create a 4-digit PIN to secure your app access',
      ),
    );
    return result ?? EasyAuthResult.canceled();
  }

  @override
  State<PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<PinSetupSheet> with SingleTickerProviderStateMixin {
  int _step = 1; // 1 = enter pin, 2 = confirm pin
  String _pin = '';
  String _confirmedPin = '';
  String? _errorMessage;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _shakeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.linear),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onPinChanged(String value) {
    setState(() {
      _errorMessage = null;
      if (_step == 1) {
        _pin = value;
        if (_pin.length == 4) {
          // Move to confirm step
          Future.delayed(const Duration(milliseconds: 200), () {
            if (mounted) {
              setState(() {
                _step = 2;
                _confirmedPin = '';
              });
            }
          });
        }
      } else {
        _confirmedPin = value;
        if (_confirmedPin.length == 4) {
          _verifyAndSave();
        }
      }
    });
  }

  Future<void> _verifyAndSave() async {
    if (_confirmedPin == _pin) {
      HapticFeedback.heavyImpact();
      await SecurePinStorage.saveCustomPin(_pin);
      if (mounted) {
        Navigator.of(context).pop(EasyAuthResult.success(AuthMethod.customPin));
      }
    } else {
      HapticFeedback.mediumImpact();
      _shakeController.forward(from: 0.0);
      setState(() {
        _errorMessage = 'PINs did not match. Please try again.';
        _step = 1;
        _pin = '';
        _confirmedPin = '';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shakeAnimation,
      builder: (context, child) {
        double offset = 0.0;
        if (_shakeController.isAnimating) {
          offset = sin(_shakeAnimation.value * pi * 4) * 8.0;
        }
        return Transform.translate(offset: Offset(offset, 0), child: child);
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
        decoration: BoxDecoration(
          color: const Color(0xFF131D31),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: const Color(0xFF6366F1).withValues(alpha: 0.35),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.6),
              blurRadius: 30,
              spreadRadius: 10,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 44,
              height: 4,
              margin: const EdgeInsets.only(bottom: 18),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Icon Header
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF6366F1).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.pin_rounded, color: Color(0xFF818CF8), size: 28),
            ),
            const SizedBox(height: 12),

            // Title
            Text(
              _step == 1 ? widget.title : 'Confirm Security PIN',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),

            // Subtitle
            Text(
              _step == 1 ? widget.subtitle : 'Re-enter your 4-digit PIN to confirm',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 14),

            // Error notice
            if (_errorMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.4)),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Color(0xFFEF4444), fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ),

            // Numeric Keypad
            PinKeypadWidget(
              currentPin: _step == 1 ? _pin : _confirmedPin,
              onPinChanged: _onPinChanged,
              primaryColor: const Color(0xFF818CF8),
            ),
            const SizedBox(height: 16),

            // Cancel
            TextButton(
              onPressed: () => Navigator.of(context).pop(EasyAuthResult.canceled()),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
          ],
        ),
      ),
    );
  }
}
