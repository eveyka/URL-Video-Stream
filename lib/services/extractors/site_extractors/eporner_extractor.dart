import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../utils/constants.dart';
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class EpornerExtractor {
  static bool isMatch(String url) {
    return url.toLowerCase().contains('eporner');
  }

  static String? extractId(String url) {
    final match = RegExp(r'eporner\.com/(?:video-|hd-porn/|embed/)?([a-zA-Z0-9]+)', caseSensitive: false).firstMatch(url);
    return match?.group(1);
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final videoId = extractId(rawUrl);
      String? title;
      String? thumbnail;
      String? streamUrl;

      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'application/json, text/html, */*',
      };

      // ── Step 1: Eporner API v2 ──
      if (videoId != null && videoId.isNotEmpty && videoId.length >= 4) {
        final apiTarget = 'https://www.eporner.com/api/v2/video/id/?id=$videoId&format=json';
        final List<Uri> apiCandidates = [
          Uri.parse(apiTarget),
        ];

        if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
          apiCandidates.add(Uri.parse('${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(apiTarget)}'));
        }
        if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
          final renderBase = AppConstants.renderBackendUrl.trim().replaceAll(RegExp(r'/+$'), '');
          apiCandidates.add(Uri.parse('$renderBase/proxy-image?url=${Uri.encodeComponent(apiTarget)}'));
        }

        for (final apiUri in apiCandidates) {
          try {
            final res = await http.get(apiUri, headers: headers).timeout(const Duration(seconds: 6));
            if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
              final data = json.decode(res.body);
              if (data is Map) {
                if (data['title'] != null && data['title'].toString().trim().isNotEmpty) {
                  title = BaseExtractor.cleanHtmlText(data['title'].toString());
                }
                if (data['default_thumb'] is Map && data['default_thumb']['src'] != null) {
                  thumbnail = data['default_thumb']['src'].toString();
                }

                final filesMap = data['sources'] ?? data['files'];
                if (filesMap is Map) {
                  for (final key in ['1080p', '720p', '480p', '360p', 'mp4', 'hls']) {
                    if (filesMap[key] != null) {
                      final val = filesMap[key];
                      if (val is Map) {
                        streamUrl = val['src']?.toString() ?? val['mp4']?.toString();
                      } else if (val is String) {
                        streamUrl = val;
                      }
                      if (streamUrl != null && streamUrl.isNotEmpty) break;
                    }
                  }
                }

                if (streamUrl != null && streamUrl.isNotEmpty) break;
              }
            }
          } catch (_) {}
        }
      }

      // ── Step 2: Direct URL construction fallback for Eporner ──
      if ((streamUrl == null || streamUrl.isEmpty) && videoId != null && videoId.isNotEmpty) {
        streamUrl = 'https://gvideo.eporner.com/$videoId/$videoId.mp4';
      }

      // Fallback title / thumbnail
      title ??= BaseExtractor.generateTitleFromUrl(uri);
      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = BaseExtractor.cleanUrl(thumbnail);
      }

      if (streamUrl != null && streamUrl.isNotEmpty) {
        String? duration;
        String? uploadDate;

        try {
          final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 4));
          if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
            duration = BaseExtractor.extractDurationFromHtml(res.body);
            uploadDate = BaseExtractor.extractUploadDateFromHtml(res.body);
          }
        } catch (_) {}

        return ExtractionResult(
          success: true,
          extractedMp4Url: BaseExtractor.cleanUrl(streamUrl),
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: '18+ / Adult',
          duration: duration,
          videoUploadDate: uploadDate,
          message: 'Eporner video stream extracted successfully',
        );
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: BaseExtractor.generateTitleFromUrl(uri),
      message: 'Could not extract Eporner video.',
    );
  }
}
