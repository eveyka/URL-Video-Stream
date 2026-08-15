import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class XVideosExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('xvideos') || lower.contains('xnxx');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Cookie': 'platform=pc; ageVerified=1',
      };

      final response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      if (response.statusCode == 200) {
        final body = response.body;

        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'html5player\.setVideoTitle\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');

        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*(?:XVideos|XNXX).*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'html5player\.setVideoUrlLow\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)') ??
            BaseExtractor.extractTag(body, r'html5player\.setThumbUrl\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)');

        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }

        // Direct Stream (High / Low / HLS)
        String? streamUrl = BaseExtractor.extractTag(body, r'html5player\.setVideoUrlHigh\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)') ??
            BaseExtractor.extractTag(body, r'html5player\.setVideoHLS\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)') ??
            BaseExtractor.extractTag(body, r'html5player\.setVideoUrlLow\s*\(\s*["\x27]([^"\x27]+)["\x27]\s*\)');

        if (streamUrl == null || streamUrl.isEmpty) {
          final mMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)[^\s"<>]*', caseSensitive: false).firstMatch(body);
          if (mMatch != null) streamUrl = mMatch.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl);
          final duration = BaseExtractor.extractDurationFromHtml(body);
          final uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

          return ExtractionResult(
            success: true,
            extractedMp4Url: streamUrl,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'XVideos / XNXX stream extracted successfully',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract XVideos content.',
    );
  }
}
