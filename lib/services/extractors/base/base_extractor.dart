import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/bulk_media_item.dart';
import '../models/bulk_extraction_result.dart';
import '../models/extraction_result.dart';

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
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&ndash;', '-')
        .replaceAll('&mdash;', '-')
        .trim();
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
    final fullUrl = uri.toString();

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
      name = name.replaceAll(RegExp(r'-[a-zA-Z0-9]{7,12}$'), '');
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
}
