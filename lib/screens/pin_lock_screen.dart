// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/pin_lock_service.dart';

/// Uygulama açılırken / arka plandan dönüldüğünde gösterilen PIN ekranı.
class PinLockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  const PinLockScreen({super.key, required this.onUnlocked});

  @override
  State<PinLockScreen> createState() => _PinLockScreenState();
}

class _PinLockScreenState extends State<PinLockScreen> {
  final _pinService = PinLockService();
  final _entered = <String>[];
  bool _isChecking = false;
  String? _error;

  static const _primaryColor = Color(0xFF00BFA5);

  void _onKeyPressed(String value) {
    if (_isChecking) return;
    setState(() {
      _error = null;
      if (value == 'del') {
        if (_entered.isNotEmpty) _entered.removeLast();
      } else if (_entered.length < 4) {
        _entered.add(value);
      }
    });
    if (_entered.length == 4) _verify();
  }

  Future<void> _verify() async {
    setState(() => _isChecking = true);
    final pin = _entered.join();
    final ok = await _pinService.verifyPin(pin);
    if (!mounted) return;

    if (ok) {
      HapticFeedback.mediumImpact();
      widget.onUnlocked();
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _isChecking = false;
        _entered.clear();
        _error = 'PIN hatalı, tekrar deneyin';
      });
    }
  }

  Widget _buildDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(4, (index) {
        final filled = index < _entered.length;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: filled ? _primaryColor : Colors.transparent,
            border: Border.all(
              color: _error != null ? Colors.red : _primaryColor,
              width: 2,
            ),
          ),
        );
      }),
    );
  }

  Widget _buildKey(String label, {String? value, IconData? icon}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _onKeyPressed(value ?? label),
            child: Container(
              height: 68,
              alignment: Alignment.center,
              child: icon != null
                  ? Icon(icon, color: const Color(0xFF1C1C1E), size: 26)
                  : Text(
                      label,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF1C1C1E),
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 60),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: const BoxDecoration(
                color: _primaryColor,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.lock, color: Colors.white, size: 40),
            ),
            const SizedBox(height: 24),
            const Text(
              'PIN Kodunuzu Girin',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                color: Color(0xFF1C1C1E),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Bilgilerinizi korumak için uygulama kilitli',
              style: TextStyle(fontSize: 14, color: Color(0xFF8E8E93)),
            ),
            const SizedBox(height: 36),
            _buildDots(),
            const SizedBox(height: 12),
            SizedBox(
              height: 22,
              child: Text(
                _error ?? '',
                style: const TextStyle(
                  color: Colors.red,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Row(children: [
                    _buildKey('1'),
                    _buildKey('2'),
                    _buildKey('3'),
                  ]),
                  Row(children: [
                    _buildKey('4'),
                    _buildKey('5'),
                    _buildKey('6'),
                  ]),
                  Row(children: [
                    _buildKey('7'),
                    _buildKey('8'),
                    _buildKey('9'),
                  ]),
                  Row(children: [
                    const Spacer(),
                    _buildKey('0'),
                    _buildKey('', value: 'del', icon: Icons.backspace_outlined),
                  ]),
                ],
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
