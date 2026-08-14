import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class IndianSexStoriesExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('indiansexstories3.com') || lower.contains('indiansexstories');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final response = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final body = response.body;

        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*IndianSexStories.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }

        // Stream URL from video_url JS var or contentUrl or source src
        String? streamUrl;
        final vMatch = RegExp(r"video_url\s*:\s*[']([^']+)[']", caseSensitive: false).firstMatch(body) ??
            RegExp(r'video_url\s*:\s*"([^"]+)"', caseSensitive: false).firstMatch(body) ??
            RegExp(r'"contentUrl"\s*:\s*"([^"]+)"', caseSensitive: false).firstMatch(body);

        if (vMatch != null) {
          streamUrl = vMatch.group(1);
        }

        if (streamUrl == null || streamUrl.isEmpty) {
          final srcMatch = RegExp('<source[^>]+src=["\'](https?://[^"\']+)["\']', caseSensitive: false).firstMatch(body);
          if (srcMatch != null) streamUrl = srcMatch.group(1);
        }

        if (streamUrl == null || streamUrl.isEmpty) {
          final cdnMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?', caseSensitive: false).firstMatch(body);
          if (cdnMatch != null) streamUrl = cdnMatch.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl.replaceAll(r'\/', '/').replaceAll('&amp;', '&'));
          return ExtractionResult(
            success: true,
            extractedMp4Url: streamUrl,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            message: 'IndianSexStories video stream extracted successfully!',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract IndianSexStories content.',
    );
  }
}
