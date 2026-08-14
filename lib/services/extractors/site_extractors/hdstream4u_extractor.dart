import 'package:http/http.dart' as http;
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class HDStream4UExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hdstream4u') || lower.contains('hdstream');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    final headers = {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Referer': 'https://${uri.host}/',
    };

    final List<Uri> urlsToTry = [uri];
    final String path = uri.path;
    final List<String> segments = path.split('/').where((s) => s.isNotEmpty).toList();
    final String fileCode = segments.isNotEmpty ? segments.last : '';

    if (fileCode.isNotEmpty) {
      if (path.contains('/file/')) {
        urlsToTry.add(Uri.parse('https://${uri.host}/e/$fileCode'));
        urlsToTry.add(Uri.parse('https://${uri.host}/embed/$fileCode'));
        urlsToTry.add(Uri.parse('https://${uri.host}/v/$fileCode'));
      } else if (path.contains('/e/') || path.contains('/v/')) {
        urlsToTry.add(Uri.parse('https://${uri.host}/file/$fileCode'));
      }
    }

    String? videoTitle;
    String? thumbnailUrl;
    String? extractedVideoUrl;

    for (final targetUri in urlsToTry) {
      try {
        final response = await http.get(targetUri, headers: headers).timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) continue;

        final body = response.body;

        // 1. Title
        videoTitle ??= BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'name="twitter:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>') ??
            BaseExtractor.extractTag(body, '<h1[^>]*>(.*?)</h1>');

        if (videoTitle != null) {
          videoTitle = BaseExtractor.cleanHtmlText(videoTitle)
              .replaceAll(RegExp(r'\s*[-|–—]\s*HDStream4u.*$', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s*[-|–—]\s*HDStream.*$', caseSensitive: false), '')
              .replaceAll(RegExp(r'^Watch\s+', caseSensitive: false), '')
              .trim();
        }

        // 2. Thumbnail
        thumbnailUrl ??= BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'poster\s*:\s*["\x27]([^"\x27]+)["\x27]') ??
            BaseExtractor.extractTag(body, r'poster="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'image\s*:\s*["\x27]([^"\x27]+)["\x27]');

        if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
          thumbnailUrl = BaseExtractor.cleanUrl(thumbnailUrl);
        }

        // 3. Direct Video Source
        final sourceMatch = RegExp(r'sources\s*:\s*\[\s*\{[^}]*file\s*:\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(body) ??
            RegExp(r'file\s*:\s*["\x27]([^"\x27]+\.(?:mp4|m3u8)[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(body) ??
            RegExp(r'src\s*:\s*["\x27]([^"\x27]+\.(?:mp4|m3u8)[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(body) ??
            RegExp(r'<source[^>]+src="([^"]+)"', caseSensitive: false).firstMatch(body) ??
            RegExp(r'<video[^>]+src="([^"]+)"', caseSensitive: false).firstMatch(body);

        if (sourceMatch != null && sourceMatch.group(1) != null) {
          extractedVideoUrl = BaseExtractor.cleanUrl(sourceMatch.group(1)!);
        }

        if (extractedVideoUrl == null || extractedVideoUrl.isEmpty) {
          final mediaRegex = RegExp(r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?', caseSensitive: false);
          for (final m in mediaRegex.allMatches(body)) {
            final candidate = BaseExtractor.cleanUrl(m.group(0) ?? '');
            if (candidate.isNotEmpty && !candidate.contains('ads')) {
              extractedVideoUrl = candidate;
              break;
            }
          }
        }

        if (extractedVideoUrl != null && extractedVideoUrl.isNotEmpty) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: extractedVideoUrl,
            title: videoTitle ?? BaseExtractor.generateTitleFromUrl(uri),
            thumbnailUrl: thumbnailUrl ?? '',
            category: 'Movies',
            message: 'HDStream4u stream extracted successfully!',
          );
        }
      } catch (_) {}
    }

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract HDStream4u content.',
    );
  }
}
