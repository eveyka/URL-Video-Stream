import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class DailymotionExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('dailymotion') || lower.contains('dai.ly');
  }

  static String? extractId(String url) {
    final match = RegExp(r'(?:video/|dai\.ly/)([a-zA-Z0-9]+)', caseSensitive: false).firstMatch(url);
    return match?.group(1);
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final videoId = extractId(rawUrl);
      if (videoId != null && videoId.isNotEmpty) {
        final embedUrl = 'https://www.dailymotion.com/player/metadata/video/$videoId';
        final response = await http.get(Uri.parse(embedUrl), headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data is Map) {
            final title = data['title']?.toString() ?? BaseExtractor.generateTitleFromUrl(uri);
            final thumbnail = data['posters']?['600']?.toString() ?? data['posters']?['default']?.toString() ?? '';
            final qualitiesMap = data['qualities'] as Map?;
            String? streamUrl;

            if (qualitiesMap != null && qualitiesMap['auto'] is List && (qualitiesMap['auto'] as List).isNotEmpty) {
              streamUrl = qualitiesMap['auto'][0]['url']?.toString();
            }

            if (streamUrl != null && streamUrl.isNotEmpty) {
              return ExtractionResult(
                success: true,
                extractedMp4Url: BaseExtractor.cleanUrl(streamUrl),
                title: BaseExtractor.cleanHtmlText(title),
                thumbnailUrl: BaseExtractor.cleanUrl(thumbnail),
                category: 'Entertainment',
                message: 'Dailymotion stream extracted via metadata API',
              );
            }
          }
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Dailymotion content.',
    );
  }
}
