import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class YuppTVExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('yupptv') || lower.contains('yuppcdn');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final response = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        final body = response.body;

        String title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>') ??
            BaseExtractor.generateTitleFromUrl(uri);
        title = BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*YuppTV.*$', caseSensitive: false), '').trim();

        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"');

        String? streamUrl = BaseExtractor.extractTag(body, r'file\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]') ??
            BaseExtractor.extractTag(body, r'src\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]');

        if (streamUrl == null || streamUrl.isEmpty) {
          final m3u8Match = RegExp(r'https?://[^\s"<>]+\.m3u8[^\s"<>]*', caseSensitive: false).firstMatch(body);
          if (m3u8Match != null) streamUrl = m3u8Match.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: BaseExtractor.cleanUrl(streamUrl),
            title: title,
            thumbnailUrl: thumbnail != null ? BaseExtractor.cleanUrl(thumbnail) : '',
            category: 'Live TV',
            message: 'YuppTV Live Channel Extracted Successfully!',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract YuppTV channel.',
    );
  }
}
