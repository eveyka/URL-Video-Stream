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
        'Accept-Language': 'en-US,en;q=0.9',
        'Cookie': 'platform=pc; ageVerified=1; IS_MOBILE=0',
      };

      final titleFromSlug = BaseExtractor.generateTitleFromUrl(uri);

      // Build candidate URLs prioritizing unblocked xhopen mirror
      final List<Uri> candidateUris = [];

      if (uri.host.toLowerCase().contains('xhamster')) {
        final xhopenHost = uri.host.toLowerCase().replaceAll(RegExp(r'xhamster\d*'), 'xhopen');
        candidateUris.add(uri.replace(host: xhopenHost));
      }
      candidateUris.add(uri);

      // Extract video ID for embed endpoints fallback
      final videoIdMatch = RegExp(r'-xh([a-zA-Z0-9]+)(?:[/?#]|$)', caseSensitive: false).firstMatch(rawUrl) ??
          RegExp(r'/videos/[^/]+-([a-zA-Z0-9]{5,12})(?:[/?#]|$)', caseSensitive: false).firstMatch(rawUrl);
      final videoId = videoIdMatch?.group(1);
      if (videoId != null && videoId.isNotEmpty) {
        candidateUris.add(Uri.parse('https://xhopen.com/embed/$videoId'));
        candidateUris.add(Uri.parse('https://xhamster.com/embed/$videoId'));
      }

      String body = '';
      for (final candidate in candidateUris) {
        try {
          final response = await http.get(candidate, headers: headers).timeout(const Duration(seconds: 6));
          if (response.statusCode == 200 && response.body.trim().isNotEmpty && response.body.length > 500) {
            body = response.body;
            break;
          }
        } catch (_) {}
      }

      // 1. Title Extraction
      String? title;
      if (body.isNotEmpty) {
        title = BaseExtractor.extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'content="([^"]+)"\s+property="og:title"') ??
            BaseExtractor.extractTag(body, r'<title[^>]*>(.*?)</title>');
        if (title != null && title.isNotEmpty) {
          title = BaseExtractor.cleanHtmlText(title)
              .replaceAll(RegExp(r'\s*[-|–—]\s*(?:xHamster|xhopen|xh).*$', caseSensitive: false), '')
              .replaceAll(RegExp(r'\s*[-|–—]\s*Free Porn Videos.*$', caseSensitive: false), '')
              .replaceAll(RegExp(r'^Watch\s+', caseSensitive: false), '')
              .trim();
        }
      }
      if (title == null || title.isEmpty || title.toLowerCase() == 'xhamster video') {
        title = titleFromSlug;
      }

      // 2. Thumbnail Extraction
      String? thumbnail;
      if (body.isNotEmpty) {
        thumbnail = BaseExtractor.extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'content="([^"]+)"\s+property="og:image"') ??
            BaseExtractor.extractTag(body, r'name="twitter:image"\s+content="([^"]+)"') ??
            BaseExtractor.extractTag(body, r'"previewImageUrl"\s*:\s*"(https?:[^"]+)"') ??
            BaseExtractor.extractTag(body, r'"thumbURL"\s*:\s*"(https?:[^"]+)"') ??
            BaseExtractor.extractTag(body, r'"thumbUrl"\s*:\s*"(https?:[^"]+)"') ??
            BaseExtractor.extractTag(body, r'"buttonBackgroundUrl"\s*:\s*"(https?:[^"]+)"') ??
            BaseExtractor.extractTag(body, r'"poster"\s*:\s*"(https?:[^"]+)"') ??
            BaseExtractor.extractTag(body, r'href="(https?://[^"]+xhcdn\.com[^"]+\.(?:jpg|jpeg|webp|png)[^"]*)"') ??
            BaseExtractor.extractTag(body, r'src="(https?://[^"]+xhcdn\.com[^"]+\.(?:jpg|jpeg|webp|png)[^"]*)"');

        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
        }
      }

      // 3. Duration Extraction
      String? duration;
      if (body.isNotEmpty) {
        duration = BaseExtractor.extractDurationFromHtml(body);
        if (duration == null || duration.isEmpty) {
          final durSecMatch = RegExp(r'"duration"\s*:\s*"?(\d+|PT[^"]+)"?', caseSensitive: false).firstMatch(body);
          if (durSecMatch != null && durSecMatch.group(1) != null) {
            duration = BaseExtractor.parseIsoDuration(durSecMatch.group(1)!);
          }
        }
      }

      // 4. Upload Date Extraction
      String? uploadDate;
      if (body.isNotEmpty) {
        uploadDate = BaseExtractor.extractUploadDateFromHtml(body);
        if (uploadDate == null || uploadDate.isEmpty) {
          final dateMatch = RegExp(r'"created"\s*:\s*(\d{10})[^}]*"(?:modelName"|"id")', caseSensitive: false).firstMatch(body) ??
              RegExp(r'"created"\s*:\s*(\d{10})', caseSensitive: false).firstMatch(body);
          if (dateMatch != null && dateMatch.group(1) != null) {
            uploadDate = BaseExtractor.extractUploadDateFromHtml(dateMatch.group(1)!);
          }
        }
      }

      // 5. Stream URL Extraction
      String? streamUrl;
      if (body.isNotEmpty) {
        streamUrl = BaseExtractor.extractTag(body, r'rel="preload"\s+href="(https?://[^"]+\.m3u8[^"]*)"\s+as="fetch"') ??
            BaseExtractor.extractTag(body, r'href="(https?://video-[^"]+\.m3u8[^"]*)"') ??
            BaseExtractor.extractTag(body, r'href="(https?://[^"]+xhcdn\.com[^"]+\.m3u8[^"]*)"') ??
            BaseExtractor.extractTag(body, r'rel="preload"[^>]+href="(https?://[^"]+\.m3u8[^"]*)"') ??
            BaseExtractor.extractTag(body, r'"url"\s*:\s*"(https?://[^"]+xhcdn\.com[^"]+\.mp4[^"]*)"') ??
            BaseExtractor.extractTag(body, r'"videoUrl"\s*:\s*"(https?://[^"]+\.mp4[^"]*)"');

        if (streamUrl == null || streamUrl.isEmpty) {
          final m3u8Match = RegExp(r'https?://[^\s"<>]+?\.m3u8[^\s"<>]*', caseSensitive: false).firstMatch(body);
          if (m3u8Match != null) streamUrl = m3u8Match.group(0);
        }

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl);
        }
      }

      if (streamUrl != null && streamUrl.isNotEmpty) {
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

      return ExtractionResult(
        success: false,
        title: title,
        thumbnailUrl: thumbnail ?? '',
        category: '18+ / Adult',
        duration: duration,
        videoUploadDate: uploadDate,
        message: 'Could not extract xHamster direct video stream.',
      );
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract xHamster content.',
    );
  }
}
