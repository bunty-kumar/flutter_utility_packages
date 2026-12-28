import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class PinKeypadWidget extends StatelessWidget {
  final int pinLength;
  final String currentPin;
  final ValueChanged<String> onPinChanged;
  final VoidCallback? onBiometricTap;
  final Color primaryColor;

  const PinKeypadWidget({
    super.key,
    this.pinLength = 4,
    required this.currentPin,
    required this.onPinChanged,
    this.onBiometricTap,
    this.primaryColor = const Color(0xFF6366F1),
  });

  void _handleNumberPress(String number) {
    if (currentPin.length < pinLength) {
      HapticFeedback.lightImpact();
      onPinChanged(currentPin + number);
    }
  }

  void _handleBackspace() {
    if (currentPin.isNotEmpty) {
      HapticFeedback.selectionClick();
      onPinChanged(currentPin.substring(0, currentPin.length - 1));
    }
  }

  Widget _buildDot(int index) {
    final bool isFilled = index < currentPin.length;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(horizontal: 10),
      width: isFilled ? 18 : 14,
      height: isFilled ? 18 : 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isFilled ? primaryColor : Colors.white.withValues(alpha: 0.15),
        border: Border.all(
          color: isFilled ? primaryColor : Colors.white.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: isFilled
            ? [
                BoxShadow(
                  color: primaryColor.withValues(alpha: 0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                )
              ]
            : null,
      ),
    );
  }

  Widget _buildKeyButton(String text, {VoidCallback? onTap, Widget? customChild}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap ?? () => _handleNumberPress(text),
        borderRadius: BorderRadius.circular(40),
        child: Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.06),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
              width: 1,
            ),
          ),
          child: Center(
            child: customChild ??
                Text(
                  text,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // PIN Dots
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(pinLength, (index) => _buildDot(index)),
        ),
        const SizedBox(height: 32),

        // Keypad Grid
        Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildKeyButton('1'),
                _buildKeyButton('2'),
                _buildKeyButton('3'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildKeyButton('4'),
                _buildKeyButton('5'),
                _buildKeyButton('6'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildKeyButton('7'),
                _buildKeyButton('8'),
                _buildKeyButton('9'),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Bottom left: Biometric icon (if available) or empty
                if (onBiometricTap != null)
                  _buildKeyButton(
                    '',
                    onTap: onBiometricTap,
                    customChild: const Icon(Icons.fingerprint, color: Colors.cyanAccent, size: 28),
                  )
                else
                  const SizedBox(width: 68, height: 68),

                _buildKeyButton('0'),

                // Bottom right: Backspace
                _buildKeyButton(
                  '',
                  onTap: _handleBackspace,
                  customChild: const Icon(Icons.backspace_outlined, color: Colors.white, size: 24),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
