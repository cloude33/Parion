import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Kullanıcının isteğe bağlı PIN kilidi.
/// PIN düz metin olarak saklanmaz; SHA-256 ile hash'lenir.
class PinLockService {
  static final PinLockService _instance = PinLockService._internal();
  factory PinLockService() => _instance;
  PinLockService._internal();

  static const String _enabledKey = 'pin_lock_enabled';
  static const String _hashKey = 'pin_lock_hash';

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<bool> isPinEnabled() async {
    await init();
    return _prefs?.getBool(_enabledKey) ?? false;
  }

  Future<bool> hasPin() async {
    await init();
    final hash = _prefs?.getString(_hashKey);
    return hash != null && hash.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    await init();
    final hash = sha256.convert(utf8.encode(pin)).toString();
    await _prefs?.setString(_hashKey, hash);
    await _prefs?.setBool(_enabledKey, true);
  }

  Future<bool> verifyPin(String pin) async {
    await init();
    final stored = _prefs?.getString(_hashKey);
    if (stored == null || stored.isEmpty) return false;
    final hash = sha256.convert(utf8.encode(pin)).toString();
    return hash == stored;
  }

  Future<void> disablePin() async {
    await init();
    await _prefs?.remove(_hashKey);
    await _prefs?.setBool(_enabledKey, false);
  }
}
