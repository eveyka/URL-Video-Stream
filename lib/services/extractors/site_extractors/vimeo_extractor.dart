import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class VimeoExtractor {
  static bool isMatch(String url) {
    return url.toLowerCase().contains('vimeo');
  }

  static String? extractId(String url) {
    final match = RegExp(r'vimeo\.com/(?:video/)?([0-9]+)', caseSensitive: false).firstMatch(url);
    return match?.group(1);
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final videoId = extractId(rawUrl);
      if (videoId != null && videoId.isNotEmpty) {
        final configUrl = 'https://player.vimeo.com/video/$videoId/config';
        final response = await http.get(Uri.parse(configUrl), headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          if (data is Map && data['video'] != null) {
            final title = data['video']['title']?.toString() ?? BaseExtractor.generateTitleFromUrl(uri);
            final thumbnail = data['video']['thumbs']?['base']?.toString() ?? '';
            String? streamUrl;

            final files = data['request']?['files']?['progressive'] as List?;
            if (files != null && files.isNotEmpty) {
              // Get highest quality mp4
              files.sort((a, b) => (b['height'] ?? 0).compareTo(a['height'] ?? 0));
              streamUrl = files[0]['url']?.toString();
            }

            streamUrl ??= data['request']?['files']?['hls']?['default_cdn']?.toString();

            if (streamUrl != null && streamUrl.isNotEmpty) {
              return ExtractionResult(
                success: true,
                extractedMp4Url: BaseExtractor.cleanUrl(streamUrl),
                title: BaseExtractor.cleanHtmlText(title),
                thumbnailUrl: BaseExtractor.cleanUrl(thumbnail),
                category: 'Entertainment',
                message: 'Vimeo video stream extracted via Player Config',
              );
            }
          }
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Vimeo content.',
    );
  }
}
