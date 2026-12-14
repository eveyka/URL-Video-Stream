import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppLockProvider extends ChangeNotifier {
  static const String _keyEnabled = 'app_lock_enabled';
  static const String _keyLegacyPin = 'app_lock_pin';
  static const String _keyPinHash = 'app_lock_pin_hash_v2';
  static const String _keyPinSalt = 'app_lock_pin_salt_v2';
  static const String _keyFailedAttempts = 'app_lock_failed_attempts_v2';
  static const String _keyLockoutUntil = 'app_lock_lockout_until_v2';
  static const String _keyBiometric = 'app_lock_biometric_enabled';
  static const String _keyLockDelay = 'app_lock_delay_seconds';
  static const String _keyBlackScreenMinimize = 'app_lock_black_screen_minimize';

  static const int maxAttemptsBeforeCooldown = 5;
  static const Duration cooldownDuration = Duration(seconds: 30);

  final LocalAuthentication _auth = LocalAuthentication();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  bool _isLockEnabled = false;
  String _pinHash = '';
  String _pinSalt = '';
  int _failedAttempts = 0;
  DateTime? _lockoutUntil;
  bool _isBiometricEnabled = false;
  bool _canCheckBiometrics = false;
  bool _isUnlocked = false;
  bool _isInitialized = false;
  bool _isBlackScreenOnMinimize = true;

  // Auto-Lock Delay in seconds (-1 = On Exit Only, 0 = Instant, 1, 2, 3, 5, 10, 30, 60)
  int _lockDelaySeconds = 0;
  DateTime? _pausedTimestamp;
  bool _isAuthenticatingBiometrics = false;

  bool get isLockEnabled => _isLockEnabled;
  bool get hasPinConfigured => _pinHash.isNotEmpty && _pinSalt.isNotEmpty;
  bool get isBiometricEnabled => _isBiometricEnabled;
  bool get canCheckBiometrics => _canCheckBiometrics;
  bool get isUnlocked => _isUnlocked;
  bool get isInitialized => _isInitialized;
  bool get isBlackScreenOnMinimize => _isBlackScreenOnMinimize;
  int get lockDelaySeconds => _lockDelaySeconds;
  int get failedAttempts => _failedAttempts;

  bool get isLockedOut {
    if (_lockoutUntil == null) return false;
    if (DateTime.now().isBefore(_lockoutUntil!)) return true;
    return false;
  }

  int get remainingLockoutSeconds {
    if (_lockoutUntil == null) return 0;
    final diff = _lockoutUntil!.difference(DateTime.now()).inSeconds;
    return diff > 0 ? diff + 1 : 0;
  }

  String get lockDelayText {
    switch (_lockDelaySeconds) {
      case -1:
        return "On App Complete Exit / Close Only";
      case 0:
        return "Instant (Immediately on minimize)";
      case 1:
        return "1 Second after minimize";
      case 2:
        return "2 Seconds after minimize";
      case 3:
        return "3 Seconds after minimize";
      case 5:
        return "5 Seconds after minimize";
      case 10:
        return "10 Seconds after minimize";
      case 30:
        return "30 Seconds after minimize";
      case 60:
        return "1 Minute after minimize";
      default:
        return "${_lockDelaySeconds}s after minimize";
    }
  }

  AppLockProvider() {
    _loadSettings();
  }

  String _generateSalt() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String _hashPin(String pin, String salt) {
    final bytes = utf8.encode('$salt:$pin');
    return sha256.convert(bytes).toString();
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<void> _storePinSecurely(String pin) async {
    final salt = _generateSalt();
    final hash = _hashPin(pin, salt);
    await _secureStorage.write(key: _keyPinSalt, value: salt);
    await _secureStorage.write(key: _keyPinHash, value: hash);
    _pinSalt = salt;
    _pinHash = hash;
  }

  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isLockEnabled = prefs.getBool(_keyEnabled) ?? false;
      _isBiometricEnabled = prefs.getBool(_keyBiometric) ?? false;
      _lockDelaySeconds = prefs.getInt(_keyLockDelay) ?? 0;
      _isBlackScreenOnMinimize = prefs.getBool(_keyBlackScreenMinimize) ?? true;

      _pinHash = (await _secureStorage.read(key: _keyPinHash)) ?? '';
      _pinSalt = (await _secureStorage.read(key: _keyPinSalt)) ?? '';

      // Migrate legacy plaintext PIN from SharedPreferences if present
      final legacyPin = prefs.getString(_keyLegacyPin) ?? '';
      if (legacyPin.isNotEmpty) {
        if (_pinHash.isEmpty || _pinSalt.isEmpty) {
          await _storePinSecurely(legacyPin);
        }
        await prefs.remove(_keyLegacyPin);
      }

      final attemptsStr = await _secureStorage.read(key: _keyFailedAttempts);
      _failedAttempts = int.tryParse(attemptsStr ?? '') ?? 0;
      final lockoutStr = await _secureStorage.read(key: _keyLockoutUntil);
      if (lockoutStr != null && lockoutStr.isNotEmpty) {
        _lockoutUntil = DateTime.tryParse(lockoutStr);
      }

      _isUnlocked = !_isLockEnabled;

      await checkBiometricSupport();
      await _applyNativeSecurityFlag();
      _isInitialized = true;
      notifyListeners();
    } catch (_) {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<void> checkBiometricSupport() async {
    try {
      final bool canCheck = await _auth.canCheckBiometrics;
      final bool isSupported = await _auth.isDeviceSupported();
      final List<BiometricType> available = await _auth.getAvailableBiometrics();
      _canCheckBiometrics =
          (canCheck || isSupported) && (available.isNotEmpty || isSupported);
    } catch (e) {
      debugPrint("checkBiometricSupport error: $e");
      _canCheckBiometrics = false;
    }
    notifyListeners();
  }

  Future<bool> setLockDelaySeconds(int seconds) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_keyLockDelay, seconds);
      _lockDelaySeconds = seconds;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setBiometricEnabled(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyBiometric, value);
      _isBiometricEnabled = value;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setBlackScreenOnMinimize(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyBlackScreenMinimize, value);
      _isBlackScreenOnMinimize = value;
      await _applyNativeSecurityFlag();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _applyNativeSecurityFlag() async {
    try {
      const channel = MethodChannel('video.play.in.link_saver/media_scanner');
      final bool shouldSecure = _isLockEnabled && _isBlackScreenOnMinimize;
      await channel.invokeMethod('setSecureScreen', {'enabled': shouldSecure});
    } catch (e) {
      debugPrint("Native secure screen sync note: $e");
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    if (_isAuthenticatingBiometrics) return false;
    _isAuthenticatingBiometrics = true;
    try {
      final bool canAuth =
          await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
      if (!canAuth) return false;

      final bool didAuthenticate = await _auth.authenticate(
        localizedReason: 'Scan fingerprint to unlock LinkStream',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );
      if (didAuthenticate) {
        _isUnlocked = true;
        await _resetLockoutState();
        notifyListeners();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint("Biometric auth error: $e");
      return false;
    } finally {
      _isAuthenticatingBiometrics = false;
    }
  }

  Future<bool> enableLock(String newPin) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await _storePinSecurely(newPin);
      await prefs.setBool(_keyEnabled, true);
      await prefs.remove(_keyLegacyPin);
      _isLockEnabled = true;
      _isUnlocked = true;
      await _resetLockoutState();
      await _applyNativeSecurityFlag();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> disableLock() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyEnabled, false);
      await prefs.remove(_keyLegacyPin);
      await prefs.setBool(_keyBiometric, false);
      await _secureStorage.delete(key: _keyPinHash);
      await _secureStorage.delete(key: _keyPinSalt);
      _isLockEnabled = false;
      _pinHash = '';
      _pinSalt = '';
      _isBiometricEnabled = false;
      _isUnlocked = true;
      _pausedTimestamp = null;
      await _resetLockoutState();
      await _applyNativeSecurityFlag();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> changePin(String newPin) async {
    try {
      await _storePinSecurely(newPin);
      _isUnlocked = true;
      await _resetLockoutState();
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _resetLockoutState() async {
    _failedAttempts = 0;
    _lockoutUntil = null;
    await _secureStorage.delete(key: _keyFailedAttempts);
    await _secureStorage.delete(key: _keyLockoutUntil);
  }

  bool verifyPin(String inputPin) {
    if (isLockedOut) {
      return false;
    }
    if (_pinHash.isEmpty || _pinSalt.isEmpty) {
      return false;
    }

    final candidateHash = _hashPin(inputPin, _pinSalt);
    if (_constantTimeEquals(candidateHash, _pinHash)) {
      _isUnlocked = true;
      _failedAttempts = 0;
      _lockoutUntil = null;
      _secureStorage.delete(key: _keyFailedAttempts);
      _secureStorage.delete(key: _keyLockoutUntil);
      notifyListeners();
      return true;
    }

    _failedAttempts++;
    _secureStorage.write(
        key: _keyFailedAttempts, value: _failedAttempts.toString());
    if (_failedAttempts >= maxAttemptsBeforeCooldown) {
      _lockoutUntil = DateTime.now().add(cooldownDuration);
      _secureStorage.write(
          key: _keyLockoutUntil, value: _lockoutUntil!.toIso8601String());
    }
    notifyListeners();
    return false;
  }

  void lockApp() {
    if (_isLockEnabled) {
      _isUnlocked = false;
      notifyListeners();
    }
  }

  void onAppPaused() {
    if (!_isLockEnabled || _isAuthenticatingBiometrics) return;
    _pausedTimestamp ??= DateTime.now();

    if (_lockDelaySeconds == 0) {
      lockApp();
    }
  }

  void onAppResumed() {
    if (!_isLockEnabled || _isAuthenticatingBiometrics) return;

    final pausedTime = _pausedTimestamp;
    _pausedTimestamp = null;

    if (!_isUnlocked) return;

    if (_lockDelaySeconds == -1) {
      return;
    }

    if (_lockDelaySeconds == 0) {
      lockApp();
      return;
    }

    if (_lockDelaySeconds > 0 && pausedTime != null) {
      final elapsedMillis = DateTime.now().difference(pausedTime).inMilliseconds;
      final elapsedSeconds = DateTime.now().difference(pausedTime).inSeconds;

      if (elapsedSeconds >= _lockDelaySeconds ||
          elapsedMillis >= (_lockDelaySeconds * 1000 - 250)) {
        lockApp();
      }
    }
  }

  void setUnlocked(bool val) {
    _isUnlocked = val;
    notifyListeners();
  }
}
