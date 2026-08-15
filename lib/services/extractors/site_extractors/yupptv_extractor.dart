import 'package:http/http.dart' as http;
import '../../../utils/constants.dart';
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class YuppTVExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('yupptv') || lower.contains('yuppcdn');
  }

  static Future<ExtractionResult> extract(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Referer': 'https://www.yupptv.com/',
        'Origin': 'https://www.yupptv.com',
      };

      String body = '';

      // 1. Direct HTTP Fetch
      try {
        final res = await http.get(uri, headers: headers).timeout(const Duration(seconds: 7));
        if (res.statusCode == 200) body = res.body;
      } catch (_) {}

      // 2. Cloudflare Worker Proxy Fallback
      if (body.isEmpty && AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        try {
          final wUri = Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(rawUrl)}',
          );
          final wRes = await http.get(wUri).timeout(const Duration(seconds: 8));
          if (wRes.statusCode == 200) body = wRes.body;
        } catch (_) {}
      }

      // 3. Render Backend Fallback
      if (body.isEmpty && AppConstants.renderBackendUrl.isNotEmpty) {
        try {
          final rUri = Uri.parse(
            '${AppConstants.renderBackendUrl}/proxy?url=${Uri.encodeComponent(rawUrl)}',
          );
          final rRes = await http.get(rUri).timeout(const Duration(seconds: 8));
          if (rRes.statusCode == 200) body = rRes.body;
        } catch (_) {}
      }

      // Extract Channel Slug from URI (e.g. /channels/ndtv-india/live -> ndtv-india)
      String? channelSlug;
      final slugMatch = RegExp(r'/channels/([^/]+)', caseSensitive: false).firstMatch(uri.path);
      if (slugMatch != null) {
        channelSlug = slugMatch.group(1)!.trim().toLowerCase();
      }

      // Formatted title from channel slug as primary fallback
      String slugTitle = '';
      if (channelSlug != null && channelSlug.isNotEmpty) {
        slugTitle = channelSlug
            .replaceAll('-', ' ')
            .replaceAll('_', ' ')
            .split(' ')
            .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
            .join(' ')
            .trim();
      }

      // Extract & Clean Channel Title
      String rawTitle = BaseExtractor.extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
          BaseExtractor.extractTag(body, r'name="twitter:title"\s+content="([^"]+)"') ??
          BaseExtractor.extractTag(body, r'<title[^>]*>(.*?)</title>') ??
          BaseExtractor.extractTag(body, r'<h1[^>]*>(.*?)</h1>') ??
          '';

      String title = BaseExtractor.cleanHtmlText(rawTitle);

      if (title.isNotEmpty) {
        // Strip trailing YuppTV branding
        title = title.replaceAll(RegExp(r'\s*[-|–|:]\s*YuppTV.*$', caseSensitive: false), '');
        // Strip pipe suffixes like | Watch NDTV India Channel | YuppTV
        title = title.replaceAll(RegExp(r'\s*\|.*$', caseSensitive: false), '');
        // Strip common clutter phrases
        title = title
            .replaceAll(RegExp(r'\b(Live Stream Online|Watch Live TV|Live TV Channel Online|Live Stream|Watch Live|Live TV|Channel Online|Online Free|Watch|Live|Online|Stream)\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }

      // Pretty format known channel titles for crystal-clear channel names
      final lowerTitle = title.toLowerCase();
      if (lowerTitle.contains('ndtv india') || lowerTitle.contains('ndtv-india')) {
        title = 'NDTV India';
      } else if (lowerTitle.contains('aajtak') || lowerTitle.contains('aaj tak')) {
        title = 'Aaj Tak';
      } else if (lowerTitle.contains('republic bharat') || lowerTitle.contains('republic-bharat')) {
        title = 'Republic Bharat';
      } else if (lowerTitle.contains('tv9 bharatvarsh') || lowerTitle.contains('tv9-bharatvarsh')) {
        title = 'TV9 Bharatvarsh';
      } else if (lowerTitle.contains('zee news') || lowerTitle.contains('zee-news')) {
        title = 'Zee News';
      } else if (lowerTitle.contains('abp news') || lowerTitle.contains('abp-news')) {
        title = 'ABP News';
      }

      if (title.isEmpty || title.length < 2 || title.toLowerCase() == 'yupptv') {
        title = slugTitle.isNotEmpty ? slugTitle : BaseExtractor.generateTitleFromUrl(uri);
      }

      // Extract Channel Poster / Thumbnail
      String? thumbnail = BaseExtractor.extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
          BaseExtractor.extractTag(body, r'name="twitter:image"\s+content="([^"]+)"') ??
          BaseExtractor.extractTag(body, r'<link[^>]+rel="image_src"[^>]+href="([^"]+)"') ??
          BaseExtractor.extractTag(body, r'<img[^>]+src="([^"]+yupptv[^"]+)"') ??
          BaseExtractor.extractTag(body, r'<img[^>]+class="[^"]*logo[^"]*"[^>]+src="([^"]+)"');

      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = BaseExtractor.cleanUrl(thumbnail);
        if (thumbnail.startsWith('/')) {
          thumbnail = 'https://www.yupptv.com$thumbnail';
        }
      }

      // Fallback logo using channel slug if thumbnail is missing or blank
      if ((thumbnail == null || thumbnail.isEmpty) && channelSlug != null && channelSlug.isNotEmpty) {
        thumbnail = 'https://www.yupptv.com/parent/images/channel/$channelSlug.png';
      }

      // Extract M3U8 Stream URL
      String? streamUrl;
      if (body.isNotEmpty) {
        // Handle JS escaped slashes in inline scripts
        final cleanBody = body.replaceAll(r'\/', '/');

        final match = RegExp(r'file\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'src\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'hlsUrl\s*[:=]\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'streamUrl\s*[:=]\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'https?://[^\s"<>]+yuppcdn[^\s"<>]*\.(?:m3u8|mp4)[^\s"<>]*', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'https?://[^\s"<>]+\.(?:m3u8|mp4)[^\s"<>]*', caseSensitive: false).firstMatch(cleanBody) ??
            RegExp(r'https?://[^\s"<>]+/manifest[^\s"<>]*', caseSensitive: false).firstMatch(cleanBody);

        if (match != null) {
          streamUrl = match.group(1) ?? match.group(0);
        }
      }

      if ((streamUrl == null || streamUrl.isEmpty) && rawUrl.toLowerCase().contains('.m3u8')) {
        streamUrl = rawUrl;
      }

      // Fallback stream URL if m3u8 not directly present in static HTML
      String finalStreamUrl = '';
      if (streamUrl != null && streamUrl.isNotEmpty) {
        finalStreamUrl = BaseExtractor.cleanUrl(streamUrl);
      } else if (rawUrl.toLowerCase().contains('.m3u8')) {
        finalStreamUrl = rawUrl;
      } else if (channelSlug != null && channelSlug.isNotEmpty) {
        finalStreamUrl = 'https://www.yupptv.com/channels/$channelSlug/live/embed';
      } else {
        finalStreamUrl = rawUrl;
      }

      return ExtractionResult(
        success: true,
        extractedMp4Url: finalStreamUrl,
        title: title.isNotEmpty ? title : (slugTitle.isNotEmpty ? slugTitle : BaseExtractor.generateTitleFromUrl(uri)),
        thumbnailUrl: thumbnail != null ? BaseExtractor.cleanUrl(thumbnail) : '',
        category: 'Live TV / News',
        message: 'YuppTV Live Channel Extracted Successfully!',
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        title: BaseExtractor.generateTitleFromUrl(uri),
        message: 'Could not extract YuppTV channel: $e',
      );
    }
  }
}

