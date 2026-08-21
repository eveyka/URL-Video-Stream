import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../utils/constants.dart';
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class MkvFunExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('mkvfun') ||
        lower.contains('mkvking') ||
        lower.contains('dooplay') ||
        lower.contains('cinecalidad') ||
        lower.contains('cuevana');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final encodedUrl = Uri.encodeComponent(rawUrl);
      String body = '';

      // 1. Fetch page via Cloudflare Worker Proxy (Bypasses Cloudflare block/ISP block)
      if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        try {
          final workerUri = Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=$encodedUrl',
          );
          final workerRes = await http
              .get(workerUri)
              .timeout(const Duration(seconds: 12));
          if (workerRes.statusCode == 200 && workerRes.body.length > 300) {
            body = workerRes.body;
          }
        } catch (_) {}
      }

      // 2. Direct HTTP Fetch Fallback
      if (body.isEmpty) {
        try {
          final res = await http.get(
            uri,
            headers: BaseExtractor.defaultHeaders,
          ).timeout(const Duration(seconds: 15));
          if (res.statusCode == 200) body = res.body;
        } catch (_) {}
      }

      if (body.isEmpty) {
        return ExtractionResult(
          success: false,
          title: BaseExtractor.generateTitleFromUrl(uri),
          message: 'Failed to load page. Site may be protected or unreachable.',
        );
      }

      // 3. Extract Clean Title
      String rawTitle = BaseExtractor.extractMetaContent(body, 'og:title') ??
          BaseExtractor.extractTag(body, r'<title[^>]*>(.*?)</title>') ??
          BaseExtractor.generateTitleFromUrl(uri);

      String title = BaseExtractor.cleanHtmlText(rawTitle)
          .replaceAll(RegExp(r'\s*[-|–]\s*MkvFun\s*$', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s*[-|–]\s*MKVFun\s*$', caseSensitive: false), '')
          .trim();

      if (title.isEmpty) {
        title = BaseExtractor.generateTitleFromUrl(uri);
      }

      // 4. Extract Cover Poster / Thumbnail (TMDB / OG Image)
      String? thumbnail = BaseExtractor.extractTag(
            body,
            r'content="(https://image\.tmdb\.org[^"]+)"',
          ) ??
          BaseExtractor.extractTag(
            body,
            r'<img[^>]+src="(https://image\.tmdb\.org/t/p/[^"]+)"',
          ) ??
          BaseExtractor.extractMetaContent(body, 'og:image') ??
          BaseExtractor.extractTag(
            body,
            r'<img[^>]+class="[^"]*poster[^"]*"[^>]+src="([^"]+)"',
          );

      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = BaseExtractor.cleanUrl(thumbnail);
        if (thumbnail.startsWith('//')) thumbnail = 'https:$thumbnail';
      }

      // 5. Extract Embed URLs from data-source-embed attributes
      final List<String> embedUrls = [];
      final embedMatches = RegExp(
        r"data-source-embed=[\x22\x27]([^\x22\x27]+)[\x22\x27]",
        caseSensitive: false,
      ).allMatches(body);

      for (final match in embedMatches) {
        final url = match.group(1)?.trim();
        if (url != null && url.isNotEmpty) {
          final cleanEmbed = url.startsWith('//') ? 'https:$url' : url;
          if (!embedUrls.contains(cleanEmbed)) {
            embedUrls.add(cleanEmbed);
          }
        }
      }

      // 6. Resolve Direct Video Streams from Embeds
      String? finalPlayUrl;
      Map<String, String> finalQualities = {};

      // Strategy A: Check OK.RU embeds first (gives high-speed direct MP4 streams in 720p/480p/360p)
      for (final emb in embedUrls) {
        if (emb.contains('ok.ru/videoembed/') || emb.contains('ok.ru/video/')) {
          final okResult = await _extractOkRu(emb);
          if (okResult != null && okResult['success'] == true) {
            finalPlayUrl = okResult['bestUrl'];
            finalQualities = Map<String, String>.from(okResult['qualities'] ?? {});
            if (thumbnail == null || thumbnail.isEmpty) {
              thumbnail = okResult['poster'];
            }
            break;
          }
        }
      }

      // Strategy B: Check Molop / StreamEmbed (JWPlayer HLS master stream)
      if (finalPlayUrl == null || finalPlayUrl.isEmpty) {
        for (final emb in embedUrls) {
          if (emb.contains('molop.art') || emb.contains('streamembed.com')) {
            final molopResult = await _extractMolop(emb);
            if (molopResult != null && molopResult['success'] == true) {
              finalPlayUrl = molopResult['streamUrl'];
              finalQualities = Map<String, String>.from(molopResult['qualities'] ?? {});
              break;
            }
          }
        }
      }

      // Strategy C: Check iframe / direct media source in body
      if (finalPlayUrl == null || finalPlayUrl.isEmpty) {
        final m3u8Match = RegExp(r'https?://[^\s"<>]+(?:\.m3u8|\.mp4)[^\s"<>]*', caseSensitive: false).firstMatch(body);
        if (m3u8Match != null) {
          finalPlayUrl = m3u8Match.group(0);
        }
      }

      if (finalPlayUrl == null || finalPlayUrl.isEmpty) {
        // Fallback: If we have embed URLs, return the first embed
        if (embedUrls.isNotEmpty) {
          finalPlayUrl = embedUrls.first;
        } else {
          return ExtractionResult(
            success: false,
            title: title,
            thumbnailUrl: thumbnail ?? '',
            category: 'Movies',
            message: 'Could not find playable video streams on this page.',
          );
        }
      }

      return ExtractionResult(
        success: true,
        extractedMp4Url: finalPlayUrl,
        qualities: finalQualities.isNotEmpty ? finalQualities : null,
        title: title,
        thumbnailUrl: thumbnail ?? '',
        category: 'Movies',
        message: 'Movie Extracted Successfully!',
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        title: BaseExtractor.generateTitleFromUrl(uri),
        message: 'Error extracting MKVFun page: $e',
      );
    }
  }

  /// Extract direct MP4 streams from OK.RU videoembed
  static Future<Map<String, dynamic>?> _extractOkRu(String okUrl) async {
    try {
      String embedUrl = okUrl.trim();
      if (embedUrl.startsWith('//')) embedUrl = 'https:$embedUrl';
      final encoded = Uri.encodeComponent(embedUrl);
      String body = '';

      // Try worker proxy first as OK.RU is often geo-restricted/blocked
      if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        try {
          final workerUri = Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=$encoded',
          );
          final res = await http.get(workerUri).timeout(const Duration(seconds: 10));
          if (res.statusCode == 200) body = res.body;
        } catch (_) {}
      }

      if (body.isEmpty) {
        try {
          final res = await http.get(
            Uri.parse(embedUrl),
            headers: BaseExtractor.defaultHeaders,
          ).timeout(const Duration(seconds: 8));
          if (res.statusCode == 200) body = res.body;
        } catch (_) {}
      }

      if (body.isEmpty) return null;

      final dataOptMatch = RegExp(r'data-options="([^"]+)"').firstMatch(body);
      if (dataOptMatch == null) return null;

      final rawJson = BaseExtractor.cleanHtmlText(dataOptMatch.group(1)!);
      final dynamic parsed = jsonDecode(rawJson);
      if (parsed is! Map) return null;

      final flashvars = parsed['flashvars'];
      if (flashvars is! Map) return null;

      final metadataRaw = flashvars['metadata'];
      if (metadataRaw == null) return null;

      final dynamic metadata = metadataRaw is String ? jsonDecode(metadataRaw) : metadataRaw;
      if (metadata is! Map) return null;

      final videos = metadata['videos'];
      if (videos is! List || videos.isEmpty) return null;

      final Map<String, String> qualities = {};
      const qualityLabels = {
        'mobile': '144p',
        'lowest': '240p',
        'low': '360p',
        'sd': '480p',
        'hd': '720p',
        'full': '1080p',
        'quad': '1440p',
        'ultra': '4K',
      };

      for (final v in videos) {
        if (v is Map && v['name'] != null && v['url'] != null) {
          final rawName = v['name'].toString().toLowerCase();
          final label = qualityLabels[rawName] ?? rawName.toUpperCase();
          qualities[label] = v['url'].toString();
        }
      }

      String? bestUrl;
      for (final q in ['4K', '1440p', '1080p', '720p', '480p', '360p', '240p', '144p']) {
        if (qualities.containsKey(q)) {
          bestUrl = qualities[q];
          break;
        }
      }

      bestUrl ??= qualities.values.first;

      final poster = metadata['movie'] is Map ? metadata['movie']['poster']?.toString() : null;
      final movieTitle = metadata['movie'] is Map ? metadata['movie']['title']?.toString() : null;

      return {
        'success': true,
        'bestUrl': bestUrl,
        'qualities': qualities,
        'poster': poster ?? '',
        'title': movieTitle ?? '',
      };
    } catch (_) {
      return null;
    }
  }

  /// Extract HLS stream from Molop.art / StreamEmbed
  static Future<Map<String, dynamic>?> _extractMolop(String molopUrl) async {
    try {
      String embedUrl = molopUrl.trim();
      if (embedUrl.startsWith('//')) embedUrl = 'https:$embedUrl';
      final encoded = Uri.encodeComponent(embedUrl);
      String body = '';

      if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        try {
          final workerUri = Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=$encoded',
          );
          final res = await http.get(workerUri).timeout(const Duration(seconds: 10));
          if (res.statusCode == 200) body = res.body;
        } catch (_) {}
      }

      if (body.isEmpty) {
        try {
          final res = await http.get(
            Uri.parse(embedUrl),
            headers: BaseExtractor.defaultHeaders,
          ).timeout(const Duration(seconds: 8));
          if (res.statusCode == 200) body = res.body;
        } catch (_) {}
      }

      if (body.isEmpty) return null;

      final sniffMatch = RegExp(
        r'sniff\(["\x27]([^"\x27]+)["\x27],["\x27]([^"\x27]+)["\x27],["\x27]([^"\x27]+)["\x27]',
      ).firstMatch(body);

      if (sniffMatch != null) {
        final uid = sniffMatch.group(2);
        final md5 = sniffMatch.group(3);
        final uri = Uri.parse(embedUrl);
        final host = uri.host;
        final m3u8Url = 'https://$host/m3u8/$uid/$md5/master.txt?s=1&cache=1';

        return {
          'success': true,
          'streamUrl': m3u8Url,
          'qualities': {'1080p (HD)': m3u8Url, '720p': m3u8Url},
        };
      }
      return null;
    } catch (_) {
      return null;
    }
  }
}
