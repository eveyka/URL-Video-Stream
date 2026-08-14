import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class KamaBabaExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('kamababa') || lower.contains('cleantube');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final response = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: BaseExtractor.generateTitleFromUrl(uri),
          message: "Failed to load KamaBaba page (${response.statusCode})",
        );
      }

      final body = response.body;

      // Title
      String title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>') ??
          BaseExtractor.generateTitleFromUrl(uri);
      title = BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*KamaBaba.*$', caseSensitive: false), '').trim();

      // Thumbnail
      String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'poster="([^"]+)"');
      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = BaseExtractor.cleanUrl(thumbnail);
      }

      // Base64 Player payload (CleanTube / Player-X / custom atob streams)
      String? mp4Url;
      final qMatch = RegExp(r'player-x\.php\?q=([A-Za-z0-9+/=]+)', caseSensitive: false).firstMatch(body);
      if (qMatch != null) {
        try {
          final decoded = utf8.decode(base64.decode(qMatch.group(1)!));
          final srcMatch = RegExp(r'src="([^"]+\.(?:mp4|m3u8|webm)[^"]*)"', caseSensitive: false).firstMatch(decoded);
          if (srcMatch != null) mp4Url = srcMatch.group(1);
        } catch (_) {}
      }

      // Direct source / video tag in page body
      mp4Url ??= BaseExtractor.extractTag(body, '<source[^>]+src="([^"]+\\.mp4[^"]*)"') ??
          BaseExtractor.extractTag(body, '<video[^>]+src="([^"]+\\.mp4[^"]*)"');

      // General MP4 match
      if (mp4Url == null || mp4Url.isEmpty) {
        final cdnMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?', caseSensitive: false).firstMatch(body);
        if (cdnMatch != null) mp4Url = cdnMatch.group(0);
      }

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = BaseExtractor.cleanUrl(mp4Url);
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: '18+ / Adult',
          message: 'KamaBaba HD Video Extracted Successfully!',
        );
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract KamaBaba video.',
    );
  }
}
