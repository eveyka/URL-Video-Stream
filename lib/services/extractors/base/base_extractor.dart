
class BaseExtractor {
  static final Map<String, String> defaultHeaders = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  static String cleanUrl(String rawUrl) {
    if (rawUrl.isEmpty) return '';
    String cleaned = rawUrl.trim().replaceAll(r'\/', '/');
    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    }
    return cleaned;
  }

  static String sanitizeWebPageUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return 'https://$trimmed';
  }

  static String cleanHtmlText(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&#34;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&ndash;', '-')
        .replaceAll('&mdash;', '-')
        .replaceAll('&#x2F;', '/')
        .trim();
  }

  static String? extractMetaContent(String html, String key) {
    try {
      final p1 = RegExp('<meta[^>]+(?:property|name)=[\\x22\\x27]$key[\\x22\\x27][^>]+content=[\\x22\\x27]([^\\x22\\x27]+)[\\x22\\x27]', caseSensitive: false, dotAll: true);
      final m1 = p1.firstMatch(html);
      if (m1 != null && m1.groupCount >= 1) return m1.group(1)?.trim();

      final p2 = RegExp('<meta[^>]+content=[\\x22\\x27]([^\\x22\\x27]+)[\\x22\\x27][^>]+(?:property|name)=[\\x22\\x27]$key[\\x22\\x27]', caseSensitive: false, dotAll: true);
      final m2 = p2.firstMatch(html);
      if (m2 != null && m2.groupCount >= 1) return m2.group(1)?.trim();
    } catch (_) {}
    return null;
  }

  static String? extractTag(String html, String pattern) {
    try {
      final regExp = RegExp(pattern, caseSensitive: false, dotAll: true);
      final match = regExp.firstMatch(html);
      if (match != null && match.groupCount >= 1) {
        return match.group(1)?.trim();
      }
    } catch (_) {}
    return null;
  }

  static String generateTitleFromUrl(Uri uri) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isNotEmpty) {
      String rawSegment = segments.last;
      final lastLower = rawSegment.toLowerCase();
      if ((lastLower == 'view_video.php' || lastLower.contains('embed') || lastLower == 'index.html' || lastLower == 'play.php') &&
          segments.length > 1) {
        rawSegment = segments[segments.length - 2];
      }

      String name = Uri.decodeComponent(rawSegment);
      name = name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
      name = name.replaceAll(RegExp(r'-xh[a-zA-Z0-9]+$', caseSensitive: false), '');
      name = name.replaceAll(RegExp(r'-\d{4,12}$'), '');
      final clean = name.replaceAll('-', ' ').replaceAll('_', ' ').trim();

      if (clean.isNotEmpty && clean.toLowerCase() != 'view video php') {
        return toTitleCase(clean);
      }
    }
    return uri.host;
  }

  static String toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text.split(RegExp(r'\s+')).map((word) {
      if (word.isEmpty) return word;
      if (word.length == 1) return word.toUpperCase();
      return word[0].toUpperCase() + word.substring(1).toLowerCase();
    }).join(' ');
  }

  static String unpackJs(String code) {
    try {
      final evalMatch = RegExp(r"eval\(function\(p,a,c,k,e,r\).*?\}\('(.*?)',(\d+),(\d+),'(.*?)'\.split\('\|'\)", dotAll: true).firstMatch(code);
      if (evalMatch != null) {
        final p = evalMatch.group(1) ?? '';
        final a = int.tryParse(evalMatch.group(2) ?? '36') ?? 36;
        final c = int.tryParse(evalMatch.group(3) ?? '0') ?? 0;
        final k = (evalMatch.group(4) ?? '').split('|');
        return _unbase(p, a, c, k);
      }
    } catch (_) {}
    return code;
  }

  static String _unbase(String p, int a, int c, List<String> k) {
    String e(int c) {
      return (c < a ? '' : e(c ~/ a)) + (c % a > 35 ? String.fromCharCode(c % a + 29) : (c % a).toRadixString(36));
    }

    int count = c;
    while (count-- > 0) {
      final key = e(count);
      final val = count < k.length && k[count].isNotEmpty ? k[count] : key;
      p = p.replaceAll(RegExp('\\b$key\\b'), val);
    }
    return p;
  }

  /// Converts ISO 8601 duration format (PT1H30M15S, PT15M30S, PT4M5S) or seconds (900) to readable time format (1:30:15, 15:30, 4:05)
  static String? parseIsoDuration(String text) {
    final clean = text.trim();
    if (clean.isEmpty) return null;

    if (RegExp(r'^\d+$').hasMatch(clean)) {
      final totalSecs = int.tryParse(clean) ?? 0;
      if (totalSecs <= 0) return null;
      final hours = totalSecs ~/ 3600;
      final mins = (totalSecs % 3600) ~/ 60;
      final secs = totalSecs % 60;
      if (hours > 0) {
        return "$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
      }
      return "${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
    }

    if (RegExp(r'^\d{1,2}:\d{2}(?::\d{2})?$').hasMatch(clean)) {
      return clean;
    }

    final isoRegex = RegExp(r'^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$', caseSensitive: false);
    final match = isoRegex.firstMatch(clean);
    if (match != null) {
      final hours = int.tryParse(match.group(1) ?? '0') ?? 0;
      final mins = int.tryParse(match.group(2) ?? '0') ?? 0;
      final secs = int.tryParse(match.group(3) ?? '0') ?? 0;

      final totalSecs = (hours * 3600) + (mins * 60) + secs;
      if (totalSecs <= 0) return null;

      final h = totalSecs ~/ 3600;
      final m = (totalSecs % 3600) ~/ 60;
      final s = totalSecs % 60;

      if (h > 0) {
        return "$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}";
      }
      return "${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}";
    }

    return null;
  }

  /// Extracts duration from HTML body using Schema.org JSON-LD, OpenGraph meta, and KVS duration tags
  static String? extractDurationFromHtml(String body) {
    if (body.trim().isEmpty) return null;

    final jsonLdMatch = RegExp(r'"duration"\s*:\s*"?([^",\s}]+)"?', caseSensitive: false).firstMatch(body);
    if (jsonLdMatch != null) {
      final parsed = parseIsoDuration(jsonLdMatch.group(1)!);
      if (parsed != null) return parsed;
    }

    final metaMatch = RegExp(r'<meta\s+[^>]*(?:property|name|itemprop)="[^"]*(?:video:duration|duration)"[^>]*content="([^"]+)"', caseSensitive: false).firstMatch(body) ??
        RegExp(r'<meta\s+[^>]*content="([^"]+)"[^>]*(?:property|name|itemprop)="[^"]*(?:video:duration|duration)"', caseSensitive: false).firstMatch(body);
    if (metaMatch != null) {
      final parsed = parseIsoDuration(metaMatch.group(1)!);
      if (parsed != null) return parsed;
    }

    final htmlTagMatch = RegExp(r'<(?:span|div|em|p|td|li|strong)[^>]*(?:class|id)="[^"]*duration[^"]*"[^>]*>\s*([\d:\sA-Za-z]+)\s*</', caseSensitive: false).firstMatch(body) ??
        RegExp('duration\\s*:\\s*["\']?(\\d{1,2}:\\d{2}(?::\\d{2})?|\\d+)["\']?', caseSensitive: false).firstMatch(body) ??
        RegExp(r'<(?:span|div|em|p)[^>]*class="[^"]*(?:time|clock|length)[^"]*"[^>]*>\s*(\d{1,2}:\d{2}(?::\d{2})?)\s*</', caseSensitive: false).firstMatch(body);
    if (htmlTagMatch != null) {
      final parsed = parseIsoDuration(htmlTagMatch.group(1)!.trim());
      if (parsed != null) return parsed;
    }

    return null;
  }

  /// Extracts original upload / published date from HTML body using Schema.org JSON-LD, OpenGraph, window.initials, and Meta tags
  static String? extractUploadDateFromHtml(String body) {
    if (body.trim().isEmpty) return null;

    final jsonLdMatch = RegExp(r'"(?:uploadDate|datePublished|dateCreated|created|createdDate|created_at)"\s*:\s*"?([^",\s}]+)"?', caseSensitive: false).firstMatch(body);
    if (jsonLdMatch != null) {
      final rawDate = jsonLdMatch.group(1)!.trim();
      final formatted = _formatRawUploadDate(rawDate);
      if (formatted != null) return formatted;
    }

    final metaMatch = RegExp(r'<meta\s+[^>]*(?:property|name|itemprop)="[^"]*(?:uploadDate|datePublished|published_time|release_date|upload-date)"[^>]*content="([^"]+)"', caseSensitive: false).firstMatch(body) ??
        RegExp(r'<meta\s+[^>]*content="([^"]+)"[^>]*(?:property|name|itemprop)="[^"]*(?:uploadDate|datePublished|published_time|release_date|upload-date)"', caseSensitive: false).firstMatch(body);
    if (metaMatch != null) {
      final rawDate = metaMatch.group(1)!.trim();
      final formatted = _formatRawUploadDate(rawDate);
      if (formatted != null) return formatted;
    }

    final htmlTagMatch = RegExp(r'<time[^>]*datetime="([^"]+)"', caseSensitive: false).firstMatch(body) ??
        RegExp(r'<(?:span|div|em|p|td|time)[^>]*(?:class|id|itemprop)="[^"]*(?:date|uploaded|added|post-date|publish-date)[^"]*"[^>]*>(.*?)</', caseSensitive: false).firstMatch(body);
    if (htmlTagMatch != null) {
      final rawText = cleanHtmlText(htmlTagMatch.group(1)!).replaceAll(RegExp(r'^(?:Added|Uploaded|Published|Date|On):\s*', caseSensitive: false), '').trim();
      final formatted = _formatRawUploadDate(rawText);
      if (formatted != null) return formatted;
      if (rawText.isNotEmpty && rawText.length < 35 && !rawText.contains('<')) {
        return rawText;
      }
    }

    return null;
  }

  static String? _formatRawUploadDate(String raw) {
    final clean = raw.trim();
    if (clean.isEmpty) return null;

    if (RegExp(r'^\d{10}$').hasMatch(clean)) {
      final timestamp = int.tryParse(clean);
      if (timestamp != null && timestamp > 1000000000) {
        final dt = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
        final months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return "${dt.day} ${months[dt.month - 1]} ${dt.year}";
      }
    }

    try {
      final dt = DateTime.tryParse(clean);
      if (dt != null) {
        final months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return "${dt.day} ${months[dt.month - 1]} ${dt.year}";
      }
    } catch (_) {}
    if (clean.length <= 30) return clean;
    return null;
  }
}
