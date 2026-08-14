import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth_service.dart';
import '../models/user_model.dart';

class AuthProvider extends ChangeNotifier {
  static const String _keyIsGuest = 'is_guest_mode';
  final AuthService _authService = AuthService();

  User? _firebaseUser;
  bool _isLoading = false;
  bool _isGuest = false;
  bool _isAuthInitialized = false;
  String? _errorMessage;

  User? get firebaseUser => _firebaseUser;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _firebaseUser != null || _isGuest;
  bool get isGuest => _isGuest;
  bool get isAuthInitialized => _isAuthInitialized;
  String? get errorMessage => _errorMessage;
  bool get isAdmin {
    final email = _firebaseUser?.email?.toLowerCase() ?? '';
    return email == 'jupiterbania009@gmail.com' || email == 'rohanbania009@gmail.com';
  }

  String? _customDisplayName;
  String? _customPhotoUrl;

  UserModel get userModel {
    if (_firebaseUser != null) {
      return UserModel(
        uid: _firebaseUser!.uid,
        email: _firebaseUser!.email ?? '',
        displayName: _customDisplayName ?? _firebaseUser!.displayName ?? 'User',
        photoUrl: _customPhotoUrl ?? _firebaseUser!.photoURL ?? '',
        createdAt: DateTime.now(),
      );
    }
    return UserModel(
      uid: 'guest_101',
      email: 'guest@linkstream.app',
      displayName: _customDisplayName ?? 'Guest User',
      photoUrl: _customPhotoUrl ?? '',
      createdAt: DateTime.now(),
    );
  }

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _isGuest = prefs.getBool(_keyIsGuest) ?? false;
      try {
        _firebaseUser = _authService.currentUser;
      } catch (e) {
        debugPrint("Error getting currentUser: $e");
      }
    } catch (_) {}

    try {
      _authService.authStateChanges.listen((user) {
        _firebaseUser = user;
        _isAuthInitialized = true;
        notifyListeners();
      }, onError: (err) {
        debugPrint("Auth stream listener error: $err");
        _isAuthInitialized = true;
        notifyListeners();
      });

      // Wait up to 1 second for initial user restoration from Firebase SDK
      if (_firebaseUser == null && !_isGuest) {
        try {
          final user = await _authService.authStateChanges
              .first
              .timeout(const Duration(seconds: 1));
          _firebaseUser = user;
        } catch (_) {}
      }
    } catch (e) {
      debugPrint("Auth stream listen exception: $e");
    }

    _isAuthInitialized = true;
    notifyListeners();
  }

  Future<void> updateProfile({String? displayName, String? photoUrl}) async {
    if (displayName != null && displayName.trim().isNotEmpty) {
      _customDisplayName = displayName.trim();
    }
    if (photoUrl != null && photoUrl.trim().isNotEmpty) {
      _customPhotoUrl = photoUrl.trim();
    }

    if (_firebaseUser != null) {
      try {
        if (displayName != null && displayName.trim().isNotEmpty) {
          await _firebaseUser!.updateDisplayName(displayName.trim());
        }
        if (photoUrl != null && photoUrl.trim().isNotEmpty) {
          await _firebaseUser!.updatePhotoURL(photoUrl.trim());
        }
        await _firebaseUser!.reload();
        _firebaseUser = _authService.currentUser;
      } catch (e) {
        debugPrint("Error updating firebase user profile: $e");
      }
    }

    notifyListeners();
  }

  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final credential = await _authService.signInWithGoogle();
      _isLoading = false;
      _isGuest = false;

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool(_keyIsGuest, false);
      } catch (_) {}

      notifyListeners();
      return credential != null;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  void loginAsGuest() async {
    _isGuest = true;
    _errorMessage = null;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsGuest, true);
    } catch (_) {}

    notifyListeners();
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    await _authService.signOut();
    _isGuest = false;
    _firebaseUser = null;

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyIsGuest, false);
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }
}
