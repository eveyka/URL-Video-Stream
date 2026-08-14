import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class UniversalExtractor {
  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final response = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: BaseExtractor.generateTitleFromUrl(uri),
          message: "Failed to fetch webpage (Status: ${response.statusCode})",
        );
      }

      final body = response.body;

      // Title
      String title = BaseExtractor.extractTag(body, '"headline"\\s*:\\s*"([^"]+)"') ??
          BaseExtractor.extractTag(body, '"name"\\s*:\\s*"([^"]+)"') ??
          BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'name="twitter:title" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>') ??
          BaseExtractor.extractTag(body, '<h1[^>]*>(.*?)</h1>') ??
          BaseExtractor.generateTitleFromUrl(uri);

      title = BaseExtractor.cleanHtmlText(title);

      // Thumbnail
      String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image:secure_url" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'name="twitter:image:src" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'name="twitter:image" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'poster="([^"]+)"');

      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = BaseExtractor.cleanUrl(thumbnail);
      }

      // Stream Sniffer (HTML5 + Player Configs + Media Regex)
      String? streamUrl = BaseExtractor.extractTag(body, '<video[^>]+src="([^"]+\\.(?:mp4|m3u8|webm|mov|mkv)[^"]*)"') ??
          BaseExtractor.extractTag(body, '<source[^>]+src="([^"]+\\.(?:mp4|m3u8|webm|mov|mkv)[^"]*)"') ??
          BaseExtractor.extractTag(body, 'property="og:video:secure_url" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, 'property="og:video" content="([^"]+)"') ??
          BaseExtractor.extractTag(body, '"contentUrl"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"') ??
          BaseExtractor.extractTag(body, '"file"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"') ??
          BaseExtractor.extractTag(body, '"src"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"');

      if (streamUrl == null || streamUrl.isEmpty) {
        final cdnMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8|webm)(?:\?[^\s"<>]*)?', caseSensitive: false).firstMatch(body);
        if (cdnMatch != null) streamUrl = cdnMatch.group(0);
      }

      if (streamUrl != null && streamUrl.isNotEmpty) {
        streamUrl = BaseExtractor.cleanUrl(streamUrl);
        return ExtractionResult(
          success: true,
          extractedMp4Url: streamUrl,
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: 'Universal Media',
          message: 'Universal extractor resolved stream',
        );
      }

      return ExtractionResult(
        success: true,
        title: title,
        thumbnailUrl: thumbnail ?? '',
        category: 'Universal Media',
        message: 'Title and thumbnail extracted. Web view player ready.',
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        title: BaseExtractor.generateTitleFromUrl(uri),
        message: 'Extraction error: $e',
      );
    }
  }
}
