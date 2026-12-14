import 'dart:async';
import 'package:flutter/foundation.dart';
import 'cloudflare_api_service.dart';

class PlaybackFailureReporterService {
  static final Map<String, Timer> _cooldownTimers = {};

  /// Extract clean domain host from a given URL string
  static String extractDomain(String url) {
    if (url.isEmpty) return 'Unknown Domain';
    try {
      final uri = Uri.parse(url);
      if (uri.host.isNotEmpty) {
        return uri.host.replaceFirst(RegExp(r'^www\.'), '');
      }
    } catch (_) {}
    return 'Unknown Domain';
  }

  /// Cancel all pending cooldown timers (e.g., on teardown)
  static void disposeTimers() {
    for (final timer in _cooldownTimers.values) {
      timer.cancel();
    }
    _cooldownTimers.clear();
  }

  /// Automatically report a video playback error to the Cloudflare backend
  static Future<void> reportPlaybackFailure({
    required String url,
    required String error,
    String? linkTitle,
    String? userId,
    String? userName,
    String? userEmail,
  }) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return;

    if (_cooldownTimers.containsKey(cleanUrl)) return;
    _cooldownTimers[cleanUrl] = Timer(const Duration(minutes: 3), () {
      _cooldownTimers.remove(cleanUrl);
    });

    final domain = extractDomain(cleanUrl);
    debugPrint(
        '🚨 PlaybackFailureReporter: Auto-reporting broken stream ($domain) -> $error');

    try {
      await CloudflareApiService.instance.reportFailedPlayback(
        url: cleanUrl,
        errorMessage: error.isNotEmpty
            ? error
            : 'Playback stream failed or unplayable format',
        domain: domain,
        linkTitle: linkTitle ?? 'Untitled Video',
        userId: userId,
        userName: userName,
        userEmail: userEmail,
      );
    } catch (e) {
      debugPrint('PlaybackFailureReporter report error: $e');
    }
  }
}
