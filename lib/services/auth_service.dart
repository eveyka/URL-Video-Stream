import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../models/user_model.dart';
import 'cloudflare_api_service.dart';

class AuthService {
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: ['email', 'profile'],
  );
  final CloudflareApiService _api = CloudflareApiService.instance;

  Future<UserModel?> restoreSession() async {
    final token = await _api.getToken();
    if (token == null || token.isEmpty) return null;
    final cached = await _api.getCachedUser();
    try {
      return await _api.getMe();
    } catch (e) {
      debugPrint('AuthService.restoreSession note: $e');
      if (e is ApiException && e.statusCode == 401) {
        await _api.clearSession();
        return null;
      }
      return cached;
    }
  }

  Future<UserModel?> signInWithGoogle() async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) return null; // Cancelled

    final googleAuth = await googleUser.authentication;
    final idToken = googleAuth.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Google Sign-In did not return an ID token.');
    }

    final result = await _api.signInWithGoogleIdToken(idToken);
    return result.user;
  }

  Future<UserModel> signInAsGuest() async {
    final result = await _api.signInAsGuest();
    return result.user;
  }

  Future<UserModel> updateProfile({
    String? displayName,
    String? photoUrl,
  }) async {
    return _api.updateMe(displayName: displayName, photoUrl: photoUrl);
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    await _api.clearSession();
  }
}
