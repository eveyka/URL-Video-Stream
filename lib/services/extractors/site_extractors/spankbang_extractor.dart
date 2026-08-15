import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class SpankbangExtractor {
  static bool isMatch(String url) {
    return url.toLowerCase().contains('spankbang');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Cookie': 'age_verified=1; sb_quality=1080p',
      };

      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final body = response.body;

        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*SpankBang.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }

        // Stream URL (var stream_data = {...} or stream_url_1080p / 720p / 480p)
        String? streamUrl;
        final Map<String, String> qualities = {};

        final streamDataMatch = RegExp(r'var\s+stream_data\s*=\s*(\{[\s\S]*?\});', caseSensitive: false).firstMatch(body);
        if (streamDataMatch != null && streamDataMatch.group(1) != null) {
          try {
            final Map<String, dynamic> data = json.decode(streamDataMatch.group(1)!);
            for (final entry in data.entries) {
              final qKey = entry.key;
              if (entry.value is List && (entry.value as List).isNotEmpty) {
                final src = entry.value[0].toString();
                if (src.isNotEmpty) {
                  final cleanSrc = BaseExtractor.cleanUrl(src);
                  qualities[qKey] = cleanSrc;
                  if (streamUrl == null || qKey.contains('1080') || qKey.contains('720')) {
                    streamUrl = cleanSrc;
                  }
                }
              }
            }
          } catch (_) {}
        }

        if (streamUrl == null || streamUrl.isEmpty) {
          final mMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?', caseSensitive: false).firstMatch(body);
          if (mMatch != null) streamUrl = mMatch.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          final duration = BaseExtractor.extractDurationFromHtml(body);
          final uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

          return ExtractionResult(
            success: true,
            extractedMp4Url: BaseExtractor.cleanUrl(streamUrl),
            qualities: qualities.isNotEmpty ? qualities : null,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'Spankbang video stream extracted successfully',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Spankbang content.',
    );
  }
}
