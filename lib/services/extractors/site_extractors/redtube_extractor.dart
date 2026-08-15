import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class RedtubeExtractor {
  static bool isMatch(String url) {
    return url.toLowerCase().contains('redtube');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Cookie': 'age_verified=1; disclaimer=1; IS_MOBILE=0',
      };

      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final body = response.body;

        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*RedTube.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }

        String? streamUrl;
        final mediaMatch = RegExp(r'mediaDefinitions\s*:\s*(\[.*?\]),', dotAll: true).firstMatch(body);
        if (mediaMatch != null && mediaMatch.group(1) != null) {
          try {
            final List items = json.decode(mediaMatch.group(1)!);
            for (final item in items) {
              if (item is Map && item['videoUrl'] != null && item['videoUrl'].toString().isNotEmpty) {
                streamUrl = item['videoUrl'].toString();
                if (item['quality'] == '1080' || item['quality'] == '720') break;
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
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'Redtube video stream extracted successfully',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Redtube content.',
    );
  }
}
