import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();

  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isAuthInitialized = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  bool get isAuthenticated => _currentUser != null;
  bool get isGuest => _currentUser?.isGuest ?? false;
  bool get isAuthInitialized => _isAuthInitialized;
  String? get errorMessage => _errorMessage;

  /// Role is determined server-side via JWT / D1 and cannot be spoofed client-side
  bool get isAdmin => _currentUser?.isAdmin ?? false;

  UserModel get userModel {
    if (_currentUser != null) return _currentUser!;
    return UserModel(
      uid: '',
      email: '',
      displayName: 'Guest User',
      photoUrl: '',
      role: 'user',
      isGuest: true,
      createdAt: DateTime.now(),
    );
  }

  AuthProvider() {
    _initAuth();
  }

  Future<void> _initAuth() async {
    try {
      _currentUser = await _authService.restoreSession();
    } catch (e) {
      debugPrint('AuthProvider _initAuth error: $e');
    }
    _isAuthInitialized = true;
    notifyListeners();
  }

  Future<void> updateProfile({String? displayName, String? photoUrl}) async {
    if (_currentUser == null) return;
    try {
      final updated = await _authService.updateProfile(
        displayName: displayName?.trim(),
        photoUrl: photoUrl?.trim(),
      );
      _currentUser = updated;
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating profile: $e');
      // Optimistically update local model if offline
      _currentUser = _currentUser!.copyWith(
        displayName: (displayName != null && displayName.trim().isNotEmpty)
            ? displayName.trim()
            : _currentUser!.displayName,
        photoUrl: (photoUrl != null && photoUrl.trim().isNotEmpty)
            ? photoUrl.trim()
            : _currentUser!.photoUrl,
      );
      notifyListeners();
    }
  }

  Future<bool> signInWithGoogle() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final user = await _authService.signInWithGoogle();
      _isLoading = false;
      if (user != null) {
        _currentUser = user;
        notifyListeners();
        return true;
      }
      notifyListeners();
      return false;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<bool> loginAsGuest() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.signInAsGuest();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString();
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    _isLoading = true;
    notifyListeners();

    await _authService.signOut();
    _currentUser = null;

    _isLoading = false;
    notifyListeners();
  }
}
