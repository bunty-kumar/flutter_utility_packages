import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/auth_result.dart';
import '../services/biometric_core.dart';

enum BioSheetState { idle, scanning, success, error }

class BiometricVerifySheet extends StatefulWidget {
  final String title;
  final String subtitle;
  final BiometricCore biometricCore;
  final VoidCallback? onUsePin;
  final bool autoStart;

  const BiometricVerifySheet({
    super.key,
    this.title = 'Verify Fingerprint',
    this.subtitle = 'Touch the fingerprint sensor to authenticate',
    required this.biometricCore,
    this.onUsePin,
    this.autoStart = true,
  });

  static Future<EasyAuthResult> show(
    BuildContext context, {
    String title = 'Verify Fingerprint',
    String subtitle = 'Touch the fingerprint sensor to authenticate',
    required BiometricCore biometricCore,
    VoidCallback? onUsePin,
    bool autoStart = true,
  }) async {
    final result = await showModalBottomSheet<EasyAuthResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.75),
      builder: (context) => BiometricVerifySheet(
        title: title,
        subtitle: subtitle,
        biometricCore: biometricCore,
        onUsePin: onUsePin,
        autoStart: autoStart,
      ),
    );
    return result ?? EasyAuthResult.canceled();
  }

  @override
  State<BiometricVerifySheet> createState() => _BiometricVerifySheetState();
}

class _BiometricVerifySheetState extends State<BiometricVerifySheet>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  BioSheetState _state = BioSheetState.idle;
  String _statusText = 'Touch sensor to verify';
  String? _errorDetail;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.98, end: 1.12).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _shakeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.linear),
    );

    if (widget.autoStart) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) _startScan();
      });
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _shakeController.dispose();
    widget.biometricCore.cancelAuthentication();
    super.dispose();
  }

  Future<void> _startScan() async {
    if (_state == BioSheetState.scanning || _state == BioSheetState.success) return;

    HapticFeedback.lightImpact();

    setState(() {
      _state = BioSheetState.scanning;
      _statusText = 'Scanning fingerprint sensor...';
      _errorDetail = null;
    });

    final result = await widget.biometricCore.authenticate(
      localizedReason: widget.subtitle,
      biometricOnly: true,
    );

    if (!mounted) return;

    if (result.isSuccess) {
      HapticFeedback.heavyImpact();
      setState(() {
        _state = BioSheetState.success;
        _statusText = 'Fingerprint verified!';
      });

      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) {
        Navigator.of(context).pop(result);
      }
    } else {
      HapticFeedback.mediumImpact();
      _shakeController.forward(from: 0.0);

      setState(() {
        _state = BioSheetState.error;
        _statusText = 'Scan failed or not recognized';
        _errorDetail = result.errorMessage ?? 'Please touch the sensor again to retry.';
      });
    }
  }

  Color _getThemeColor() {
    switch (_state) {
      case BioSheetState.idle:
        return const Color(0xFF818CF8);
      case BioSheetState.scanning:
        return const Color(0xFF06B6D4);
      case BioSheetState.success:
        return const Color(0xFF10B981);
      case BioSheetState.error:
        return const Color(0xFFEF4444);
    }
  }

  IconData _getIconData() {
    switch (_state) {
      case BioSheetState.idle:
      case BioSheetState.scanning:
        return Icons.fingerprint;
      case BioSheetState.success:
        return Icons.check_circle_rounded;
      case BioSheetState.error:
        return Icons.fingerprint;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeColor = _getThemeColor();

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
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
        decoration: BoxDecoration(
          color: const Color(0xFF131D31),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: themeColor.withValues(alpha: 0.35),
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
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),

            // Title & Subtitle
            Text(
              widget.title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.white.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 32),

            // Central Sensor Button
            GestureDetector(
              onTap: (_state == BioSheetState.error || _state == BioSheetState.idle)
                  ? _startScan
                  : null,
              child: ScaleTransition(
                scale: (_state == BioSheetState.scanning || _state == BioSheetState.idle)
                    ? _pulseAnimation
                    : const AlwaysStoppedAnimation(1.0),
                child: Container(
                  width: 130,
                  height: 130,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: themeColor.withValues(alpha: 0.14),
                    border: Border.all(color: themeColor, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: themeColor.withValues(alpha: 0.35),
                        blurRadius: 28,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: Icon(
                        _getIconData(),
                        key: ValueKey<BioSheetState>(_state),
                        size: 72,
                        color: themeColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 24),

            // Status Badge
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: themeColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: themeColor.withValues(alpha: 0.35)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_state == BioSheetState.scanning)
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(themeColor),
                          ),
                        )
                      else
                        Icon(
                          _state == BioSheetState.success
                              ? Icons.check_circle
                              : (_state == BioSheetState.error
                                  ? Icons.error_rounded
                                  : Icons.touch_app_rounded),
                          size: 18,
                          color: themeColor,
                        ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _statusText,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: themeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_errorDetail != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      _errorDetail!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 28),

            // Retry action if scan failed
            if (_state == BioSheetState.error) ...[
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6366F1),
                  minimumSize: const Size(double.infinity, 50),
                ),
                onPressed: _startScan,
                icon: const Icon(Icons.refresh_rounded, size: 20),
                label: const Text('Touch to Retry Scan'),
              ),
              const SizedBox(height: 12),
            ],

            // Secondary Buttons (Use PIN only if fallback enabled, and Cancel)
            Row(
              children: [
                if (widget.onUsePin != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        side: BorderSide(color: Colors.white.withValues(alpha: 0.2)),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () {
                        Navigator.of(context).pop(EasyAuthResult.switchToPin());
                      },
                      child: const Text('Use PIN'),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      foregroundColor: Colors.white54,
                    ),
                    onPressed: () => Navigator.of(context).pop(EasyAuthResult.canceled()),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
