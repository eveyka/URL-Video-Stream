import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class XHamsterExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('xhamster') ||
        lower.contains('xhopen') ||
        lower.contains('xhcdn') ||
        lower.contains('xhvid') ||
        RegExp(r'xh[0-9a-z-]*\.(?:com|one|net|org|im|cc|to|me|link)', caseSensitive: false).hasMatch(lower);
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Cookie': 'platform=pc; ageVerified=1; IS_MOBILE=0',
      };

      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final body = response.body;

        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*xHamster.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '"previewImageUrl"\\s*:\\s*"([^"]+)"');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }

        // HLS Stream Preload link
        String? streamUrl = BaseExtractor.extractTag(body, r'rel="preload"[^>]+href="(https?://[^"]+\.m3u8[^"]*)"') ??
            BaseExtractor.extractTag(body, r'href="(https?://video-[a-z]+\.xhcdn\.com[^"]+\.m3u8[^"]*)"');

        String? duration = BaseExtractor.extractDurationFromHtml(body);
        String? uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl);
          return ExtractionResult(
            success: true,
            extractedMp4Url: streamUrl,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'xHamster video stream extracted successfully!',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract xHamster content.',
    );
  }
}
