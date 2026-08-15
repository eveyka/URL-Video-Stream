import 'dart:convert';
import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class YouPornExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('you-porn') || lower.contains('youporn');
  }

  static String? extractId(String url) {
    final match = RegExp(r'/watch/(\d+)', caseSensitive: false).firstMatch(url);
    return match?.group(1);
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final videoId = extractId(rawUrl);
      if (videoId != null && videoId.isNotEmpty) {
        final oembedUrl = 'https://www.youporn.com/oembed.json?url=${Uri.encodeComponent(rawUrl)}';
        try {
          final res = await http.get(Uri.parse(oembedUrl), headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 6));
          if (res.statusCode == 200) {
            final data = json.decode(res.body);
            if (data is Map && data['title'] != null) {
              final title = BaseExtractor.cleanHtmlText(data['title'].toString());
              final thumb = data['thumbnail_url']?.toString() ?? '';

              // Fetch main page for stream URL
              final pageRes = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 10));
              if (pageRes.statusCode == 200) {
                final body = pageRes.body;
                final streamMatch = RegExp(r'"videoUrl"\s*:\s*"([^"]+)"', caseSensitive: false).firstMatch(body) ??
                    RegExp(r'"contentUrl"\s*:\s*"([^"]+)"', caseSensitive: false).firstMatch(body) ??
                    RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)[^\s"<>]*', caseSensitive: false).firstMatch(body);

                if (streamMatch != null) {
                  final streamUrl = BaseExtractor.cleanUrl(streamMatch.group(1) ?? streamMatch.group(0)!);
                  final duration = BaseExtractor.extractDurationFromHtml(body);
                  final uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

                  return ExtractionResult(
                    success: true,
                    extractedMp4Url: streamUrl,
                    title: title,
                    thumbnailUrl: BaseExtractor.cleanUrl(thumb),
                    category: '18+ / Adult',
                    duration: duration,
                    videoUploadDate: uploadDate,
                    message: 'YouPorn video stream extracted',
                  );
                }
              }
            }
          }
        } catch (_) {}
      }

      // Direct HTML fallback
      final pageRes = await http.get(uri, headers: BaseExtractor.defaultHeaders).timeout(const Duration(seconds: 10));
      if (pageRes.statusCode == 200) {
        final body = pageRes.body;
        final title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ?? BaseExtractor.generateTitleFromUrl(uri);
        final thumb = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ?? '';
        final streamMatch = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)[^\s"<>]*', caseSensitive: false).firstMatch(body);
        final duration = BaseExtractor.extractDurationFromHtml(body);
        final uploadDate = BaseExtractor.extractUploadDateFromHtml(body);

        if (streamMatch != null) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: BaseExtractor.cleanUrl(streamMatch.group(0)!),
            title: BaseExtractor.cleanHtmlText(title),
            thumbnailUrl: BaseExtractor.cleanUrl(thumb),
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: uploadDate,
            message: 'YouPorn video stream extracted',
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract YouPorn video.',
    );
  }
}
