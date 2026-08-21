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
    String cleaned = rawUrl.replaceAll(r'\/', '/').replaceAll('&amp;', '&').trim();
    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    }
    return cleaned;
  }

  /// Check whether a Pornhub thumbnail URL is permanent (non-expiring)
  static bool isPermanentPornhubThumbnail(String rawUrl) {
    if (rawUrl.isEmpty) return false;
    final lower = rawUrl.toLowerCase();
    if (lower.contains('ei.phncdn.com/videos/')) return true;
    if (lower.contains('validto=4') && (lower.contains('phncdn') || lower.contains('pornhub'))) return true;
    return false;
  }

  /// Extract permanent non-expiring Pornhub thumbnail URL from page HTML or flashvars
  static String extractPermanentThumbnail(String body) {
    if (body.isEmpty) return '';

    // 1. Check twitter:image tag
    final twMatch = RegExp(
      r'<meta\s+(?:name|property)="twitter:image"\s+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(body) ??
    RegExp(
      r'<meta\s+content="([^"]+)"\s+(?:name|property)="twitter:image"',
      caseSensitive: false,
    ).firstMatch(body);

    if (twMatch != null) {
      final twUrl = cleanPornhubThumbnailUrl(twMatch.group(1) ?? '');
      if (isPermanentPornhubThumbnail(twUrl)) {
        return twUrl;
      }
    }

    // 2. Check og:image tag for permanent static ei.phncdn.com
    final ogMatch = RegExp(
      r'<meta\s+property="og:image"\s+content="([^"]+)"',
      caseSensitive: false,
    ).firstMatch(body) ??
    RegExp(
      r'<meta\s+content="([^"]+)"\s+property="og:image"',
      caseSensitive: false,
    ).firstMatch(body);

    if (ogMatch != null) {
      final ogUrl = cleanPornhubThumbnailUrl(ogMatch.group(1) ?? '');
      if (isPermanentPornhubThumbnail(ogUrl)) {
        return ogUrl;
      }
    }

    // 3. Check media_path in flashvars/JSON (e.g., "/202503/14/465751895/")
    final mpMatch = RegExp(r'"media_path"\s*:\s*"((?:[^"\\]|\\.)*)"').firstMatch(body);
    if (mpMatch != null) {
      final rawMp = mpMatch.group(1) ?? '';
      final cleanMp = rawMp.replaceAll(r'\/', '/').replaceAll(RegExp(r'^/+'), '').replaceAll(RegExp(r'/+$'), '');
      if (cleanMp.isNotEmpty) {
        final escapedMp = RegExp.escape(cleanMp);
        final eiMpRegex = RegExp(
          r"""https?:(?:\/\/|\/\/|//)ei\.phncdn\.com(?:\/|/)videos(?:\/|/)""" + escapedMp + r"""(?:\/|/)[^\s"'<>]+""",
          caseSensitive: false,
        );
        final eiMpMatch = eiMpRegex.firstMatch(body);
        if (eiMpMatch != null) {
          final found = cleanPornhubThumbnailUrl(eiMpMatch.group(0) ?? '');
          if (found.isNotEmpty && !found.contains('{index}')) {
            return found;
          }
        }
      }
    }

    // 4. Any long-validity token (validto=4[0-9]{9}) specifically under /videos/
    final lvMatch = RegExp(
      r"""https?:(?:\/\/|//)[^\s"'<>]+phncdn[^\s"'<>]+(?:\/|/)videos(?:\/|/)[^\s"'<>]+\.(?:jpg|webp|jpeg|png)[^\s"'<>]*validto=4[0-9]{9}[^\s"'<>]*""",
      caseSensitive: false,
    ).firstMatch(body);
    if (lvMatch != null) {
      final found = cleanPornhubThumbnailUrl(lvMatch.group(0) ?? '');
      if (found.isNotEmpty) {
        return found;
      }
    }

    // 5. Any static non-expiring ei.phncdn.com thumbnail under /videos/
    for (final sm in RegExp(
      r"""https?:(?:\/\/|//)ei\.phncdn\.com(?:\/|/)videos(?:\/|/)[^\s"'<>]+\.(?:jpg|webp|jpeg|png)(?:\?[^\s"'<>]*)?""",
      caseSensitive: false,
    ).allMatches(body)) {
      final u = cleanPornhubThumbnailUrl(sm.group(0) ?? '');
      if (u.isNotEmpty && !u.contains('{index}') && (u.contains('original') || u.contains('thumbs_'))) {
        return u;
      }
    }

    // Fallback
    if (twMatch != null) {
      final u = cleanPornhubThumbnailUrl(twMatch.group(1) ?? '');
      if (u.isNotEmpty) return u;
    }
    if (ogMatch != null) {
      final u = cleanPornhubThumbnailUrl(ogMatch.group(1) ?? '');
      if (u.isNotEmpty) return u;
    }

    return '';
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

        // Permanent Thumbnail
        String thumbnail = extractPermanentThumbnail(body);
        if (thumbnail.isEmpty) {
          final ogFallback = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
              BaseExtractor.extractTag(body, 'poster="([^"]+)"');
          if (ogFallback != null && ogFallback.isNotEmpty) {
            thumbnail = cleanPornhubThumbnailUrl(ogFallback);
          }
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
            thumbnailUrl: thumbnail,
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
