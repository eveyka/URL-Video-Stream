import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class PornhubExtractor {
  static bool isMatch(String url) {
    return url.toLowerCase().contains('pornhub');
  }

  static String cleanPornhubThumbnailUrl(String rawUrl) {
    if (rawUrl.isEmpty) return '';
    String cleaned = rawUrl.replaceAll(r'\/', '/').trim();
    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    }
    return cleaned;
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        final headers = {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
          'Accept-Language': 'en-US,en;q=0.9',
          'Referer': 'https://${uri.host}/',
          'Cookie':
              'platform=pc; ageVerified=1; hasVisited=1; cookiesBannerSeen=1; accessAgeDisclaimerPH=1; RTA=1; age_verified=1; disclaimer=1; IS_MOBILE=0',
          'Cache-Control': 'no-cache',
          'Pragma': 'no-cache',
        };

        final response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));

        if (response.statusCode != 200) {
          if (attempt == 0) continue;
          return ExtractionResult(
            success: false,
            message: "Page load failed (${response.statusCode}). Try again.",
          );
        }

        final body = response.body;

        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        if (title != null) {
          title = BaseExtractor.cleanHtmlText(title)
              .replaceAll(RegExp(r'\s*(?:[-|–—]|on)\s*Pornhub(?:\.com|\.org)?\s*$', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s*[-|–—]\s*Free Porn Videos\s*$', caseSensitive: false), '')
              .trim();
        }

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = cleanPornhubThumbnailUrl(thumbnail);
        }

        // Direct Video Stream URL via flashvars
        String? streamUrl;
        final flashvarMatch = RegExp(r'mediaDefinitions\s*:\s*(\[.*?\])', dotAll: true).firstMatch(body);
        if (flashvarMatch != null && flashvarMatch.group(1) != null) {
          try {
            final List mediaList = json.decode(flashvarMatch.group(1)!);
            for (final item in mediaList) {
              if (item is Map && item['videoUrl'] != null && item['videoUrl'].toString().isNotEmpty) {
                streamUrl = item['videoUrl'].toString();
                break;
              }
            }
          } catch (_) {}
        }

        if (streamUrl == null || streamUrl.isEmpty) {
          final m3u8Match = RegExp(r'https?://[^\s"<>]+\.m3u8[^\s"<>]*', caseSensitive: false).firstMatch(body);
          if (m3u8Match != null) streamUrl = m3u8Match.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl);
          final duration = BaseExtractor.extractDurationFromHtml(body);
          final uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

          return ExtractionResult(
            success: true,
            extractedMp4Url: streamUrl,
            title: title ?? 'Pornhub Video',
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'Pornhub video stream extracted',
          );
        }
      } catch (_) {}
    }

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Pornhub content.',
    );
  }
}
