import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class TeraboxExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('terabox') || lower.contains('1024tera') || lower.contains('teraboxapp') || lower.contains('mirrobox');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      };

      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final body = response.body;

        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*TeraBox.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');

        String? streamUrl = BaseExtractor.extractTag(body, r'"dlink"\s*:\s*"([^"]+)"') ??
            BaseExtractor.extractTag(body, r'"fast_dlink"\s*:\s*"([^"]+)"');

        if (streamUrl == null || streamUrl.isEmpty) {
          final cdnMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?', caseSensitive: false).firstMatch(body);
          if (cdnMatch != null) streamUrl = cdnMatch.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl.replaceAll(r'\/', '/'));
          return ExtractionResult(
            success: true,
            extractedMp4Url: streamUrl,
            title: title,
            thumbnailUrl: thumbnail != null ? BaseExtractor.cleanUrl(thumbnail) : '',
            category: 'General',
            message: 'Terabox file stream extracted successfully',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Terabox content.',
    );
  }
}
