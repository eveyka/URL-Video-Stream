import 'package:http/http.dart' as http;
import '../../../utils/constants.dart';
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class IndianSexStoriesExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('indiansexstories3.com') || lower.contains('indiansexstories');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Referer': 'https://${uri.host}/',
      };

      final List<Map<String, dynamic>> candidateSpecs = [
        {'uri': uri, 'isWorker': false},
      ];
      if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        candidateSpecs.add({
          'uri': Uri.parse('${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(rawUrl)}'),
          'isWorker': true,
        });
      }
      if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
        final renderBase = AppConstants.renderBackendUrl.trim().replaceAll(RegExp(r'/+$'), '');
        candidateSpecs.add({
          'uri': Uri.parse('$renderBase/proxy?url=${Uri.encodeComponent(rawUrl)}'),
          'isWorker': true,
        });
      }

      String body = '';
      bool fetchedViaWorker = false;
      for (final spec in candidateSpecs) {
        try {
          final candidateUri = spec['uri'] as Uri;
          final res = await http.get(candidateUri, headers: headers).timeout(const Duration(seconds: 8));
          if (res.statusCode == 200 && res.body.length > 200) {
            body = res.body;
            fetchedViaWorker = spec['isWorker'] as bool;
            break;
          }
        } catch (_) {}
      }

      if (body.isNotEmpty) {
        // Title
        String? title = BaseExtractor.extractTag(body, 'property="og:title" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? BaseExtractor.cleanHtmlText(title).replaceAll(RegExp(r'\s*[-|–]\s*IndianSexStories.*$', caseSensitive: false), '').trim()
            : BaseExtractor.generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail = BaseExtractor.extractTag(body, 'property="og:image" content="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'poster="([^"]+)"') ??
            BaseExtractor.extractTag(body, 'preview_url\\s*:\\s*["\x27]([^"\x27]+)["\x27]');
        if (thumbnail != null && thumbnail.isNotEmpty) {
          thumbnail = BaseExtractor.cleanUrl(thumbnail);
          if (thumbnail.startsWith('//')) thumbnail = 'https:$thumbnail';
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

        // Duration & Upload Date
        String? duration = BaseExtractor.extractDurationFromHtml(body);
        String? videoUploadDate = BaseExtractor.extractUploadDateFromHtml(body);

        if (streamUrl != null && streamUrl.isNotEmpty) {
          streamUrl = BaseExtractor.cleanUrl(streamUrl.replaceAll(r'\/', '/').replaceAll('&amp;', '&'));

          String proxiedStreamUrl = streamUrl;
          if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
            proxiedStreamUrl =
                '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(streamUrl)}&referer=${Uri.encodeComponent('https://www.indiansexstories3.com/')}';
          }

          final Map<String, String> qualities = {};
          if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
            qualities['Worker Proxy HD (ISP Bypass)'] = proxiedStreamUrl;
          }
          qualities['Direct HD'] = streamUrl;

          // Default to Worker Proxy stream URL if fetched via worker or if worker is available for seamless ISP bypass
          final finalPlayUrl = (fetchedViaWorker && AppConstants.cloudflareWorkerUrl.isNotEmpty)
              ? proxiedStreamUrl
              : streamUrl;

          return ExtractionResult(
            success: true,
            extractedMp4Url: finalPlayUrl,
            qualities: qualities.isNotEmpty ? qualities : null,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: '18+ / Adult',
            duration: duration,
            videoUploadDate: videoUploadDate,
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

