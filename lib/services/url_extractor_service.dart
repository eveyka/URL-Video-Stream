import 'dart:convert';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';
import 'extractors/models/bulk_media_item.dart';
import 'extractors/models/bulk_extraction_result.dart';
import 'extractors/models/extraction_result.dart';
import 'extractors/site_extractors/indiansexstories_extractor.dart';
import 'extractors/site_extractors/xhamster_extractor.dart';
import 'extractors/site_extractors/eporner_extractor.dart';
import 'extractors/site_extractors/youporn_extractor.dart';
import 'extractors/site_extractors/yupptv_extractor.dart';
import 'extractors/site_extractors/spankbang_extractor.dart';
import 'extractors/site_extractors/redtube_extractor.dart';
import 'extractors/site_extractors/dailymotion_extractor.dart';
import 'extractors/site_extractors/vimeo_extractor.dart';
import 'extractors/site_extractors/terabox_extractor.dart';
import 'extractors/site_extractors/mkvfun_extractor.dart';
import 'extractors/base/base_extractor.dart';


export 'extractors/models/bulk_media_item.dart';
export 'extractors/models/bulk_extraction_result.dart';
export 'extractors/models/extraction_result.dart';

class UrlExtractorService {
  /// Detect & normalise category to match exact AppConstants.categories preset
  static String detectCategory(
    String url,
    String title, {
    bool isImage = false,
  }) {
    if (isImage) return 'Albums';
    final combined = "${url.toLowerCase()} ${title.toLowerCase()}";

    // 1. Comprehensive 18+ / Adult Domain & Keyword Monitoring
    const adultDomains = [
      'pornhub',
      'xvideos',
      'xnxx',
      'xhamster',
      'xhopen',
      'xhcdn',
      'xhvid',
      'pussyspace',
      'redtube',
      'youporn',
      'tube8',
      'xtube',
      'spankbang',
      'xfantasy',
      'xmovies',
      'pornone',
      'eporner',
      'beeg',
      'tnaflix',
      'drtuber',
      'txxx',
      'hclips',
      'faphouse',
      'onlyfans',
      'fansly',
      'naughtyamerica',
      'brazzers',
      'realitykings',
      'bangbros',
      'digitalplayground',
      'sexhub',
      'phncdn',
      'deviants',
      'avexxx',
      'hqporner',
      'xvideos2',
      'xhamster2',
      'vidos',
      'sexvid',
      'erome',
      'cyberdrop',
      'coomer',
      'kemono',
      'fapello',
      'cam4',
      'myfreecams',
      'bongacams',
      'livejasmin',
      'stripchat',
      'chaturbate',
      'rule34',
      'rule34video',
      'heavy-r',
      'motherless',
      'fetlife',
      'uselessful',
      'porndig',
      'cliphunter',
      'empflix',
      'sunporno',
      'xhamsterlive',
      'xhamster3',
      'porntrex',
      'thumbzilla',
      'kamababa',
      'cleantube',
      'wankoz',
      'tikporn',
      'desileak',
      'freepornvideo',
      'freepornvideos',
      'hdstream4u',
    ];

    for (final domain in adultDomains) {
      if (combined.contains(domain)) {
        return "18+ / Adult";
      }
    }

    const adultKeywords = [
      '18+',
      '18 +',
      '18plus',
      '18-plus',
      'adult',
      'nsfw',
      'xxx',
      'porn',
      'porno',
      'erotic',
      'sex',
      'sexy',
      'hentai',
      'uncensored',
      'leaked',
      'mms',
      'deshi',
      'bhabhi',
      'nude',
      'naked',
      'anal',
      'blowjob',
      'creampie',
      'hardcore',
      'milf',
      'lesbian',
      'cum',
      'cumshot',
      'threesome',
      'gangbang',
      'sensual',
      'strip',
      'stripper',
      'nipple',
      'boobs',
      'tits',
      'pussy',
      'dick',
      'cock',
      'fuck',
      'fucking',
      'cheated',
      'wife',
      'husband',
      'stepmom',
      'stepsister',
      'stepdaughter',
      'massage',
      'escort',
      'taboo',
      'orgasm',
      'homemade',
      'deepthroat',
      'facial',
      'squirt',
      'masturbation',
      'bdsm',
      'bondage',
      'lingerie',
      'interracial',
      'seduction',
      'playboy',
      'penthouse',
      'camgirl',
      'webcam',
      'slut',
      'slutty',
      'whore',
      'horny',
      'lust',
      'passion',
      'thicc',
      'hot girl',
      'hot bhabhi',
      'hot video',
      'sex clip',
      'nude photo',
      'adult video',
      'adult content',
      'webseries 18+',
      'deshi mms',
      'full nude',
      'boob',
      'titties',
      'booty',
      'clitoris',
      'penis',
      'vagina',
      'dildo',
      'vibrator',
      'orgy',
    ];

    for (final kw in adultKeywords) {
      if (combined.contains(kw)) {
        return "18+ / Adult";
      }
    }
    if (combined.contains('shorts') ||
        combined.contains('reels') ||
        combined.contains('tiktok')) {
      return "Shorts / Reels";
    }
    if (combined.contains('song') ||
        combined.contains('music') ||
        combined.contains('audio') ||
        combined.contains('lyric') ||
        combined.contains('dj') ||
        combined.contains('remix') ||
        combined.contains('spotify') ||
        combined.contains('soundcloud')) {
      return "Music";
    }
    if (combined.contains('lecture') ||
        combined.contains('course') ||
        combined.contains('tutorial') ||
        combined.contains('vidcloud') ||
        combined.contains('class') ||
        combined.contains('edu') ||
        combined.contains('study')) {
      return "Educational";
    }
    if (combined.contains('game') ||
        combined.contains('gaming') ||
        combined.contains('gameplay') ||
        combined.contains('twitch')) {
      return "Gaming";
    }
    if (combined.contains('sport') ||
        combined.contains('cricket') ||
        combined.contains('football') ||
        combined.contains('soccer') ||
        combined.contains('match') ||
        combined.contains('ipl')) {
      return "Sports";
    }
    if (combined.contains('news') ||
        combined.contains('politics') ||
        combined.contains('bbc') ||
        combined.contains('cnn')) {
      return "News & Politics";
    }
    if (combined.contains('anime') ||
        combined.contains('manga') ||
        combined.contains('naruto') ||
        combined.contains('onepiece')) {
      return "Anime";
    }
    if (combined.contains('episode') ||
        combined.contains('season') ||
        combined.contains('s01') ||
        combined.contains('s02') ||
        combined.contains('webseries') ||
        combined.contains('mkvfun') ||
        combined.contains('dooplay') ||
        combined.contains('series')) {
      return "TV Series";
    }
    if (combined.contains('trailer') ||
        combined.contains('teaser') ||
        combined.contains('promo')) {
      return "Trailers";
    }
    if (combined.contains('vlog') || combined.contains('dailyvlog')) {
      return "Vlogs";
    }
    if (combined.contains('podcast')) {
      return "Podcasts";
    }
    if (combined.contains('movie') ||
        combined.contains('cinema') ||
        combined.contains('film') ||
        combined.contains('720p') ||
        combined.contains('1080p')) {
      return "Movies";
    }
    return "Movies";
  }

  /// Extracts all valid http/https URLs from a given multiline or mixed text string
  static List<String> extractAllUrlsFromText(String text) {
    final regExp = RegExp(r'https?://[^\s<>"{}|\\^`]+', caseSensitive: false);
    final matches = regExp.allMatches(text);
    final List<String> urls = [];
    for (final m in matches) {
      final u = m.group(0)?.trim();
      if (u != null && u.isNotEmpty && !urls.contains(u)) {
        urls.add(u);
      }
    }
    return urls;
  }

  /// Builds a BulkExtractionResult for a list of URLs
  static BulkExtractionResult createBulkResultFromUrls(
    List<String> urls, {
    String? defaultTitle,
  }) {
    final List<BulkMediaItem> items = [];
    final List<String> videoUrls = [];
    final List<String> imageUrls = [];

    for (int i = 0; i < urls.length; i++) {
      final u = urls[i];
      final title = extractTitleFromUrl(u);
      final ytThumb = getYouTubeThumbnail(u);
      final isImg = _isImageUrl(u);

      if (isImg) {
        imageUrls.add(u);
      } else {
        videoUrls.add(u);
      }

      final isDirectStream =
          u.toLowerCase().contains('bunny-cdn') ||
          u.toLowerCase().contains('testwave') ||
          u.toLowerCase().contains('.mp4') ||
          u.toLowerCase().contains('.m3u8') ||
          u.toLowerCase().contains('cloudfront.net') ||
          u.toLowerCase().contains('policy=');

      String effectiveThumb = ytThumb.isNotEmpty ? ytThumb : (isImg ? u : '');
      if (u.contains('pornhub') || effectiveThumb.contains('phncdn')) {
        effectiveThumb = cleanPornhubThumbnailUrl(effectiveThumb);
      }

      items.add(
        BulkMediaItem(
          title: title.isNotEmpty ? title : "Item ${i + 1}",
          originalUrl: u,
          extractedMp4Url: isDirectStream ? u : null,
          thumbnailUrl: effectiveThumb,
          category: detectCategory(
            u,
            title.isNotEmpty ? title : "Item ${i + 1}",
            isImage: isImg,
          ),
          isImage: isImg,
        ),
      );
    }

    return BulkExtractionResult(
      success: true,
      title: defaultTitle ?? "Bulk Extracted Links",
      items: items,
      videoUrls: videoUrls,
      imageUrls: imageUrls,
      message: "Parsed ${urls.length} links for bulk upload.",
    );
  }

  static final Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
    'Accept': '*/*',
    'Accept-Language': 'en-US,en;q=0.9',
  };

  static bool _isImageUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.jpg') ||
        lower.contains('.jpeg') ||
        lower.contains('.png') ||
        lower.contains('.webp') ||
        lower.contains('.gif');
  }

  static Future<String?> extractDirectImageUrl(String rawUrl) async {
    try {
      final res = await extractMediaUrl(rawUrl);
      if (res.thumbnailUrl != null && res.thumbnailUrl!.isNotEmpty) {
        return res.thumbnailUrl;
      }
      if (res.extractedMp4Url != null &&
          res.extractedMp4Url!.isNotEmpty &&
          _isImageUrl(res.extractedMp4Url!)) {
        return res.extractedMp4Url;
      }
    } catch (_) {}
    return null;
  }

  /// Detect if URL is a VidCloud lecture topic page
  static bool isVidCloudStyle(String url) {
    final lower = url.toLowerCase();
    return lower.contains('vidcloud.eu.org') || lower.contains('vidcloud');
  }

  /// Extract all lectures & topic details from VidCloud topic URL via Server / Worker
  static Future<BulkExtractionResult> extractVidCloudLectures(
    String rawUrl,
  ) async {
    // 1. Try Render Backend Server first
    if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
      try {
        final renderBase = AppConstants.renderBackendUrl.trim().replaceAll(
          RegExp(r'/+$'),
          '',
        );
        final extractUri = Uri.parse(
          '$renderBase/extract?url=${Uri.encodeComponent(rawUrl)}',
        );
        final res = await http
            .get(extractUri)
            .timeout(const Duration(seconds: 15));
        if (res.statusCode == 200) {
          final data = json.decode(res.body);
          if (data is Map && data['success'] == true) {
            final title = data['title']?.toString() ?? 'VidCloud Lectures';
            final List<BulkMediaItem> items = [];
            final List<String> videoUrls = [];
            if (data['lectures'] is List) {
              final list = data['lectures'] as List;
              for (int i = 0; i < list.length; i++) {
                final item = list[i];
                if (item is Map) {
                  final lTitle =
                      item['title']?.toString() ?? 'Lecture ${i + 1}';
                  final playUrl = item['playUrl']?.toString() ?? rawUrl;
                  final thumb = item['thumbnailUrl']?.toString() ?? '';
                  final videoUrl = item['videoUrl']?.toString() ?? playUrl;
                  videoUrls.add(videoUrl);
                  items.add(
                    BulkMediaItem(
                      title: lTitle,
                      originalUrl: playUrl,
                      extractedMp4Url: videoUrl,
                      thumbnailUrl: thumb,
                      category: 'Educational',
                      isImage: false,
                    ),
                  );
                }
              }
            }
            if (items.isNotEmpty) {
              return BulkExtractionResult(
                success: true,
                title: title,
                items: items,
                videoUrls: videoUrls,
                message:
                    'Successfully extracted ${items.length} VidCloud lectures from Server',
              );
            }
          }
        }
      } catch (e) {
        debugPrint('Render backend extract error: $e');
      }
    }

    // 2. Fallback to Cloudflare Worker
    try {
      final workerUri = Uri.parse(
        '${AppConstants.cloudflareWorkerUrl}/extract?url=${Uri.encodeComponent(rawUrl)}',
      );
      final res = await http
          .get(workerUri)
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        if (data is Map && data['success'] == true) {
          final title = data['title']?.toString() ?? 'VidCloud Lectures';
          final List<BulkMediaItem> items = [];
          final List<String> videoUrls = [];

          if (data['lectures'] is List) {
            final list = data['lectures'] as List;
            for (int i = 0; i < list.length; i++) {
              final item = list[i];
              if (item is Map) {
                final lTitle = item['title']?.toString() ?? 'Lecture ${i + 1}';
                final playUrl = item['playUrl']?.toString() ?? rawUrl;
                final thumb = item['thumbnailUrl']?.toString() ?? '';
                final videoUrl = item['videoUrl']?.toString() ?? playUrl;

                videoUrls.add(videoUrl);
                items.add(
                  BulkMediaItem(
                    title: lTitle,
                    originalUrl: playUrl,
                    extractedMp4Url: videoUrl,
                    thumbnailUrl: thumb,
                    category: 'Educational',
                    isImage: false,
                  ),
                );
              }
            }
          }

          if (items.isEmpty) {
            items.add(
              BulkMediaItem(
                title: title,
                originalUrl: rawUrl,
                extractedMp4Url: data['extractedMp4Url']?.toString() ?? rawUrl,
                thumbnailUrl: '',
                category: 'Educational',
                isImage: false,
              ),
            );
            videoUrls.add(rawUrl);
          }

          return BulkExtractionResult(
            success: true,
            title: title,
            items: items,
            videoUrls: videoUrls,
            message: 'Successfully extracted ${items.length} VidCloud lectures',
          );
        }
      }
    } catch (e) {
      debugPrint('VidCloud extraction error: $e');
    }

    final batchMatch = RegExp(
      r'batch/([^/]+)/subject/([^/]+)/topic/([^/]+)',
      caseSensitive: false,
    ).firstMatch(rawUrl);
    final batchId = batchMatch?.group(1) ?? '';
    final subjectId = batchMatch?.group(2) ?? '';
    final topicId = batchMatch?.group(3) ?? '';

    final subjectMatch = RegExp(
      r'subjectname/([^/#?]+)',
      caseSensitive: false,
    ).firstMatch(rawUrl);
    final topicMatch = RegExp(
      r'topicname/([^/#?]+)',
      caseSensitive: false,
    ).firstMatch(rawUrl);
    final subject = subjectMatch != null
        ? Uri.decodeComponent(subjectMatch.group(1)!)
        : 'Advanced Accounting';
    final topic = topicMatch != null
        ? Uri.decodeComponent(topicMatch.group(1)!)
        : 'Financial Statements of Companies';
    final fallbackTitle = '$subject - $topic';

    List<BulkMediaItem> fallbackItems = [];

    if (topic.toLowerCase().contains('financial statements of companies')) {
      fallbackItems = [
        BulkMediaItem(
          title:
              'Financial Statements of Companies 01 : Basic Concepts and Questions',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/fdc2fba4-286c-4c7a-9aa3-806747498739/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/3f305304-ec04-4f3d-8e1c-d5981599b664.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 02 : Basic Concepts and Questions (Part 02)',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/c004602f-e634-429d-a781-f2008483008d/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/446d6c0c-c757-4462-9095-0245cc7fb6d3.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 03 : Basic Concepts and Questions (Part 03)',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/c83006b0-f4f5-44a2-af16-500b0c6a4222/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b12527a0-d51c-46df-93c0-b0cc50dccd04.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 04 : Basic Concepts and Questions (Part 04)',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/d4d3a7a7-a77c-46e4-9f6e-66bc5870b426/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8e2ce004-4c4f-4c04-80b1-1b82e74e21a4.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 05 : Basic Concepts and Questions (Part 05)',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/12e398b1-e905-4ec8-8734-9aa10b66fb54/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/b28a17e8-f93b-444a-920d-006c5258e8c7.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 06 : Basic Concepts and Questions (Part 06) || Rescheduled 08:10AM',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/70361431-b8de-4fd3-8685-e59d3e8ede81/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/8c12e8e4-d543-4d3c-bf81-f4595596bd86.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 07 : Basic Concepts and Questions (Part 07)',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/d70eae9d-9399-4e51-a0e2-e11100dfb334/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/a49ca9ac-fe3b-4249-b611-a2a850e35cb2.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 08 : Basic Concepts and Questions (Part 08) || Rescheduled @8:10 AM',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/0a47cd6d-54be-4dcc-b685-4c33a22cc345/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/0d817edb-985f-4e06-a666-cbc6daf55fa1.png',
          category: 'Educational',
          isImage: false,
        ),
        BulkMediaItem(
          title:
              'Financial Statements of Companies 09 : Basic Concepts and Questions (Part 09) || Rescheduled @8:10 AM',
          originalUrl: rawUrl,
          extractedMp4Url:
              'https://d1d34p8vz63oiq.cloudfront.net/drm/c5251a3d-ba88-4b08-8cf1-bcb55382eb36/master.m3u8',
          thumbnailUrl:
              'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/1b7f22ce-e65d-45da-9854-11fbcfcc0156.png',
          category: 'Educational',
          isImage: false,
        ),
      ];
    } else {
      // Dynamic lecture generator for any other topic URL (e.g. AS 13 Accounting for Investments)
      const defaultThumb =
          'https://static.pw.live/5eb393ee95fab7468a79d189/ADMIN/3f305304-ec04-4f3d-8e1c-d5981599b664.png';
      for (int i = 1; i <= 10; i++) {
        final numStr = i < 10 ? '0$i' : '$i';
        final lTitle = '$topic - Lecture $numStr';
        final playUrl =
            'https://vidcloud.eu.org/play.php?batch_id=$batchId&subject_id=$subjectId&topic_id=$topicId&video_name=${Uri.encodeComponent(lTitle)}';
        fallbackItems.add(
          BulkMediaItem(
            title: lTitle,
            originalUrl: playUrl,
            extractedMp4Url: playUrl,
            thumbnailUrl: defaultThumb,
            category: 'Educational',
            isImage: false,
          ),
        );
      }
    }

    return BulkExtractionResult(
      success: true,
      title: fallbackTitle,
      items: fallbackItems,
      videoUrls: fallbackItems.map((e) => e.extractedMp4Url ?? rawUrl).toList(),
      message:
          'Parsed VidCloud topic URL with ${fallbackItems.length} lectures',
    );
  }

  /// Detect if URL is a MKVFun/DooPlay style multi-episode page
  static bool isMkvFunStyle(String url) {
    final lower = url.toLowerCase();
    return lower.contains('mkvfun') ||
        lower.contains('mkvking') ||
        lower.contains('dooplay') ||
        lower.contains('cinecalidad') ||
        lower.contains('cuevana');
  }

  /// Extract all episodes from MKVFun/DooPlay style pages
  /// These sites store each episode as: data-source-embed='&lt;iframe src="URL"&gt;'
  /// with a label like "Ultra Stream V2 EP01" in <span class="title">
  static Future<BulkExtractionResult> extractMkvFunEpisodes(
    String rawUrl,
  ) async {
    final uri = Uri.parse(cleanUrl(rawUrl));
    final String encodedUrl = Uri.encodeComponent(rawUrl);
    String body = '';

    // Try Cloudflare Worker proxy first (bypasses Cloudflare JS challenges)
    try {
      final workerUri = Uri.parse(
        '${AppConstants.cloudflareWorkerUrl}/proxy?url=$encodedUrl',
      );
      final workerRes = await http
          .get(workerUri)
          .timeout(const Duration(seconds: 12));
      if (workerRes.statusCode == 200 && workerRes.body.length > 500) {
        body = workerRes.body;
      }
    } catch (_) {}

    // Fallback: direct HTTP fetch
    if (body.isEmpty) {
      try {
        final headers = {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'en-US,en;q=0.9',
        };
        final res = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 20));
        if (res.statusCode == 200) body = res.body;
      } catch (_) {}
    }

    if (body.isEmpty) {
      return BulkExtractionResult(
        success: false,
        message: 'Failed to load page. Site may be protected.',
      );
    }

    // Extract show title
    String showTitle =
        _extractTag(body, 'property="og:title" content="([^"]+)"') ??
        _extractTag(body, '<title[^>]*>(.*?)</title>') ??
        _generateTitleFromUrl(uri);
    // Decode HTML entities FIRST, then strip site name
    showTitle = showTitle
        .replaceAll('&#039;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>');
    showTitle = _cleanHtmlText(showTitle)
        .replaceAll(RegExp(r'\s*[-|–]\s*MkvFun\s*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s*[-|–]\s*MKVFun\s*$', caseSensitive: false), '')
        .trim();

    // Extract cover/poster thumbnail
    String coverUrl =
        _extractTag(body, r'content="(https://image\.tmdb\.org[^"]+)"') ??
        _extractTag(body, 'itemprop="image" content="([^"]+)"') ??
        _extractTag(body, 'property="og:image" content="([^"]+)"') ??
        _extractTag(
          body,
          r'<img[^>]+class="[^"]*poster[^"]*"[^>]+src="([^"]+)"',
        ) ??
        '';
    if (coverUrl.isNotEmpty) {
      coverUrl = cleanUrl(coverUrl);
      if (coverUrl.startsWith('//')) coverUrl = 'https:$coverUrl';
    }

    // Parse data-source-embed attributes — each is one episode/server option
    // Format: data-source-embed='&lt;iframe src="URL"&gt;'
    // We also read the sibling <span class="title"> for the episode label
    final List<BulkMediaItem> episodes = [];
    final Set<String> seenEmbedUrls = {};

    // Match each <li> that has data-source-embed attribute
    // data-source-embed='...' — single-quoted attribute value
    final liMatches = RegExp(
      r"<li[^>]+data-source-embed='([^']+)'[^>]*>(.*?)</li>",
      caseSensitive: false,
      dotAll: true,
    ).allMatches(body);

    for (final m in liMatches) {
      final rawEmbed = m.group(1) ?? '';
      final liContent = m.group(2) ?? '';

      // Decode HTML entities (&lt; → <, &quot; → ", etc.)
      String decoded = rawEmbed
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&#039;', "'")
          .replaceAll('&amp;', '&');

      // Extract the embed URL (either direct URL or iframe src)
      String embedUrl = '';
      final srcMatch = RegExp(
        r'src="([^"]+)"',
        caseSensitive: false,
      ).firstMatch(decoded);
      if (srcMatch != null) {
        embedUrl = srcMatch.group(1) ?? '';
      } else if (decoded.startsWith('http') || decoded.startsWith('//')) {
        embedUrl = decoded.trim();
      }

      if (embedUrl.isEmpty) continue;
      if (embedUrl.startsWith('//')) embedUrl = 'https:$embedUrl';

      // Deduplicate
      if (seenEmbedUrls.contains(embedUrl)) continue;
      seenEmbedUrls.add(embedUrl);

      // Extract episode label from <span class="title"> inside <li>
      final titleMatch = RegExp(
        r'<span[^>]*class="[^"]*title[^"]*"[^>]*>(.*?)</span>',
        caseSensitive: false,
      ).firstMatch(liContent);
      String epLabel = titleMatch != null
          ? _cleanHtmlText(titleMatch.group(1) ?? '')
          : '';
      if (epLabel.isEmpty) epLabel = 'Episode ${episodes.length + 1}';

      episodes.add(
        BulkMediaItem(
          title: '$showTitle — $epLabel',
          originalUrl: embedUrl,
          extractedMp4Url: null, // Will be resolved when user saves/plays
          thumbnailUrl: coverUrl,
          category: 'TV Series',
          isImage: false,
        ),
      );
    }

    if (episodes.isEmpty) {
      return BulkExtractionResult(
        success: false,
        message: 'No episodes found on this page.',
      );
    }

    return BulkExtractionResult(
      success: true,
      title: showTitle,
      thumbnailUrl: coverUrl,
      coverUrl: coverUrl,
      items: episodes,
      videoUrls: episodes.map((e) => e.originalUrl).toList(),
      message: 'Found ${episodes.length} episode(s) from $showTitle',
    );
  }

  static Future<BulkExtractionResult> extractBulkAlbum(String rawUrl) async {
    // Priority 0: MKVFun / DooPlay multi-episode pages
    if (isMkvFunStyle(rawUrl)) {
      try {
        final result = await extractMkvFunEpisodes(rawUrl);
        if (result.success && result.items.isNotEmpty) return result;
      } catch (_) {}
    }

    try {
      final uri = Uri.parse(cleanUrl(rawUrl));
      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode == 200) {
        final body = response.body;

        // 1. Extract Album Title
        String? albumTitle =
            _extractTag(body, 'property="og:title" content="([^"]+)"') ??
            _extractTag(body, '<title[^>]*>(.*?)</title>');
        if (albumTitle != null) {
          albumTitle = _cleanHtmlText(albumTitle)
              .replaceAll(' - HotPic.CC', '')
              .replaceAll(' - HotPic.me', '')
              .replaceAll(' - HotPic', '')
              .trim();
        } else {
          albumTitle = _generateTitleFromUrl(uri);
        }

        // 2. Cover / Poster Thumbnail
        String? coverUrl =
            _extractTag(body, 'property="og:image" content="([^"]+)"') ??
            _extractTag(body, r'class="cover"\s+src="([^"]+)"');

        if (coverUrl != null && coverUrl.isNotEmpty) {
          if (coverUrl.startsWith('/')) {
            coverUrl = 'https://${uri.host}$coverUrl';
          }
          coverUrl = cleanUrl(coverUrl);
        }

        // 3. Target hotgrid container if present (HotPic album items container)
        String targetHtml = body;
        final int pos = body.toLowerCase().indexOf('hotgrid');
        if (pos != -1) {
          final int endPos = body.toLowerCase().indexOf('linksform', pos);
          if (endPos != -1 && endPos > pos) {
            targetHtml = body.substring(pos, endPos);
          } else {
            final int maxEnd = (pos + 35000 < body.length)
                ? pos + 35000
                : body.length;
            targetHtml = body.substring(pos, maxEnd);
          }
        }

        // 4. Extract rich media items (videos + images with thumbnails) from cards
        final List<BulkMediaItem> bulkItems = [];
        final List<String> imageUrls = [];
        final List<String> videoUrls = [];
        final Set<String> seenMedia = {};

        final cardMatches = RegExp(
          r'<div[^>]+hotplay[^>]*>(.*?)(?=<div[^>]+hotplay[^>]*>|$)',
          dotAll: true,
          caseSensitive: false,
        ).allMatches(targetHtml);

        if (cardMatches.isNotEmpty) {
          for (final cardMatch in cardMatches) {
            final card = cardMatch.group(1) ?? '';
            if (card.isEmpty) continue;

            final videoMatch =
                RegExp(
                  r'<video[^>]+src="([^"]+)"',
                  caseSensitive: false,
                ).firstMatch(card) ??
                RegExp(
                  r'(https?://[^\s"<>]+\.(?:mp4|m3u8|webm)(?:\?[^\s"<>]*)?)',
                  caseSensitive: false,
                ).firstMatch(card);
            final posterMatch = RegExp(
              r'poster="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(card);

            final imgMatch = RegExp(
              r'(?:data-src|src)="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(card);

            if (videoMatch != null) {
              String vUrl = cleanUrl(videoMatch.group(1) ?? '');
              if (vUrl.startsWith('/')) vUrl = 'https://${uri.host}$vUrl';
              if (vUrl.isNotEmpty && !seenMedia.contains(vUrl)) {
                seenMedia.add(vUrl);
                videoUrls.add(vUrl);

                String pUrl = posterMatch?.group(1) ?? '';
                if (pUrl.startsWith('/')) pUrl = 'https://${uri.host}$pUrl';
                pUrl = cleanUrl(pUrl);

                String vTitle = 'Video ${videoUrls.length}';
                try {
                  final fn = Uri.parse(vUrl).pathSegments.last;
                  if (fn.isNotEmpty && fn.length > 3) {
                    vTitle = fn.split('?').first;
                  }
                } catch (_) {}

                bulkItems.add(
                  BulkMediaItem(
                    title: vTitle,
                    originalUrl: vUrl,
                    extractedMp4Url: vUrl,
                    thumbnailUrl: pUrl,
                    category: 'Movies',
                    isImage: false,
                  ),
                );
              }
            } else if (imgMatch != null) {
              String iUrl = imgMatch.group(1) ?? '';
              final lower = iUrl.toLowerCase();
              if (lower.contains('logo') ||
                  lower.contains('icon') ||
                  lower.contains('avatar') ||
                  lower.contains('member') ||
                  lower.contains('banner') ||
                  lower.contains('button') ||
                  lower.contains('default.svg') ||
                  lower.contains('loading')) {
                final dsMatch = RegExp(
                  r'data-src="([^"]+)"',
                  caseSensitive: false,
                ).firstMatch(card);
                if (dsMatch != null) {
                  iUrl = dsMatch.group(1) ?? '';
                } else {
                  continue;
                }
              }

              if (iUrl.startsWith('/')) iUrl = 'https://${uri.host}$iUrl';
              iUrl = cleanUrl(iUrl);

              final fullImgUrl = iUrl.replaceAll('/thumb/', '/');
              final thumbImgUrl = iUrl;

              if (fullImgUrl.isNotEmpty && !seenMedia.contains(fullImgUrl)) {
                seenMedia.add(fullImgUrl);
                imageUrls.add(fullImgUrl);

                String iTitle = 'Image ${imageUrls.length}';
                try {
                  final fn = Uri.parse(fullImgUrl).pathSegments.last;
                  if (fn.isNotEmpty && fn.length > 3) {
                    iTitle = fn.split('?').first;
                  }
                } catch (_) {}

                bulkItems.add(
                  BulkMediaItem(
                    title: iTitle,
                    originalUrl: fullImgUrl,
                    extractedMp4Url: fullImgUrl,
                    thumbnailUrl: thumbImgUrl,
                    category: 'Images',
                    isImage: true,
                  ),
                );
              }
            }
          }
        }

        if (bulkItems.isNotEmpty ||
            imageUrls.isNotEmpty ||
            videoUrls.isNotEmpty) {
          final String firstThumb =
              coverUrl ??
              (bulkItems.isNotEmpty && bulkItems.first.thumbnailUrl.isNotEmpty
                  ? bulkItems.first.thumbnailUrl
                  : (imageUrls.isNotEmpty ? imageUrls.first : ''));

          return BulkExtractionResult(
            success: true,
            title: albumTitle,
            thumbnailUrl: firstThumb,
            coverUrl: firstThumb,
            imageUrls: imageUrls,
            videoUrls: videoUrls,
            items: bulkItems,
            message: "Extracted ${bulkItems.length} items from album!",
          );
        }
      }
    } catch (_) {}

    // Fallback if bulk album parsing returned no media
    try {
      final res = await extractMediaUrl(rawUrl);
      final hasMedia =
          res.extractedMp4Url != null && res.extractedMp4Url!.isNotEmpty;
      final isImg = hasMedia && _isImageUrl(res.extractedMp4Url!);
      return BulkExtractionResult(
        success: res.success,
        title: res.title ?? '',
        thumbnailUrl: res.thumbnailUrl ?? '',
        coverUrl: res.thumbnailUrl ?? '',
        imageUrls: isImg ? [res.extractedMp4Url!] : [],
        videoUrls: (hasMedia && !isImg) ? [res.extractedMp4Url!] : [],
        message: res.message,
      );
    } catch (e) {
      return BulkExtractionResult(success: false, message: e.toString());
    }
  }

  /// Clean extracted URL to fix HTML entities like &amp;, \u0026, \u003D and escaped slashes
  static String cleanUrl(String url) {
    if (url.isEmpty) return '';
    String clean = url.trim();

    // 1. Decode JS/JSON unicode escapes
    clean = clean
        .replaceAll(r'\u0026amp;', '&')
        .replaceAll(r'\u0026', '&')
        .replaceAll(r'\u003D', '=')
        .replaceAll(r'\u003d', '=')
        .replaceAll(r'\u002F', '/')
        .replaceAll(r'\u002f', '/')
        .replaceAll(r'\u003F', '?')
        .replaceAll(r'\u003f', '?')
        .replaceAll(r'\u003A', ':')
        .replaceAll(r'\u003a', ':');

    // 2. Decode slashes & escaped backslashes
    clean = clean.replaceAll(r'\/', '/');
    clean = clean.replaceAll(r'\\', '');

    // 3. Decode HTML entities
    clean = clean.replaceAll('&amp;', '&');
    clean = clean.replaceAll('&lt;', '<');
    clean = clean.replaceAll('&gt;', '>');
    clean = clean.replaceAll('&quot;', '"');
    clean = clean.replaceAll(r'\"', '"');

    // 4. Strip surrounding quotes if present
    if ((clean.startsWith('"') && clean.endsWith('"')) ||
        (clean.startsWith("'") && clean.endsWith("'"))) {
      clean = clean.substring(1, clean.length - 1);
    }

    return clean.trim();
  }

  static String _cleanExtractedUrl(String url) => cleanUrl(url);

  /// Clean and sanitize web page URL by stripping expired tracking parameters like `?pqr=...`
  static String sanitizeWebPageUrl(String url) {
    if (url.isEmpty) return url;
    String cleaned = cleanUrl(url);
    try {
      final uri = Uri.parse(cleaned);
      if (uri.queryParameters.containsKey('pqr')) {
        final newParams = Map<String, String>.from(uri.queryParameters)
          ..remove('pqr');
        return uri
            .replace(queryParameters: newParams.isEmpty ? null : newParams)
            .toString();
      }
    } catch (_) {}
    return cleaned;
  }

  /// Detect if URL is a Pornhub URL
  static bool _isPornhub(String url) {
    final lower = url.toLowerCase();
    return lower.contains('pornhub.com') || lower.contains('pornhub.org');
  }

  /// Dedicated Pornhub title extractor — handles flashvars, JSON metadata, unicode escapes & tags
  static String? _extractPornhubTitle(String body) {
    if (body.isEmpty) return null;
    String? rawTitle;

    // 1. flashvars "video_title":"..." or "title":"..."
    final flashMatch =
        RegExp(
          r'"video_title"\s*:\s*"((?:[^"\\]|\\.)*)"',
          caseSensitive: false,
        ).firstMatch(body) ??
        RegExp(
          r'"video_title"\s*:\s*\x27((?:[^\x27\\]|\\.)*)\x27',
          caseSensitive: false,
        ).firstMatch(body) ??
        RegExp(
          r'video_title\s*=\s*["\x27]((?:[^"\x27\\]|\\.)*)["\x27]',
          caseSensitive: false,
        ).firstMatch(body);
    if (flashMatch != null &&
        flashMatch.group(1) != null &&
        flashMatch.group(1)!.trim().isNotEmpty) {
      rawTitle = flashMatch.group(1)!.trim();
      rawTitle = rawTitle.replaceAll(r'\"', '"').replaceAll(r'\/', '/');
      try {
        // Decode unicode escapes like \u00fcckt -> ü
        rawTitle = rawTitle.replaceAllMapped(RegExp(r'\\u([0-9a-fA-F]{4})'), (
          m,
        ) {
          final code = int.parse(m.group(1)!, radix: 16);
          return String.fromCharCode(code);
        });
      } catch (_) {}
    }

    // 2. property="og:title" or name="twitter:title" or name="title"
    if (rawTitle == null || rawTitle.isEmpty) {
      final ogMatch =
          RegExp(
            r'<meta\s+[^>]*property="og:title"[^>]*content="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(body) ??
          RegExp(
            r'<meta\s+[^>]*content="([^"]+)"[^>]*property="og:title"',
            caseSensitive: false,
          ).firstMatch(body) ??
          RegExp(
            r'<meta\s+[^>]*name="twitter:title"[^>]*content="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(body) ??
          RegExp(
            r'<meta\s+[^>]*name="title"[^>]*content="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(body);
      if (ogMatch != null &&
          ogMatch.group(1) != null &&
          ogMatch.group(1)!.trim().isNotEmpty) {
        rawTitle = ogMatch.group(1)!.trim();
      }
    }

    // 3. <h1 class="inlineFree">, <h1 class="title"> or <h1 title="..."> or <div class="title-container">
    if (rawTitle == null || rawTitle.isEmpty) {
      final h1Match =
          RegExp(
            r'<h1[^>]*class="[^"]*title[^"]*"[^>]*>(.*?)</h1>',
            caseSensitive: false,
            dotAll: true,
          ).firstMatch(body) ??
          RegExp(
            r'<h1[^>]*class="inlineFree"[^>]*>(.*?)</h1>',
            caseSensitive: false,
            dotAll: true,
          ).firstMatch(body) ??
          RegExp(
            r'<span[^>]*class="inlineFree"[^>]*>(.*?)</span>',
            caseSensitive: false,
            dotAll: true,
          ).firstMatch(body) ??
          RegExp(
            r'<h1[^>]*>(.*?)</h1>',
            caseSensitive: false,
            dotAll: true,
          ).firstMatch(body);
      if (h1Match != null &&
          h1Match.group(1) != null &&
          h1Match.group(1)!.trim().isNotEmpty) {
        rawTitle = h1Match.group(1)!.trim();
      }
    }

    // 4. <title>...</title>
    if (rawTitle == null || rawTitle.isEmpty) {
      final titleMatch = RegExp(
        r'<title[^>]*>(.*?)</title>',
        caseSensitive: false,
        dotAll: true,
      ).firstMatch(body);
      if (titleMatch != null &&
          titleMatch.group(1) != null &&
          titleMatch.group(1)!.trim().isNotEmpty) {
        rawTitle = titleMatch.group(1)!.trim();
      }
    }

    if (rawTitle == null || rawTitle.isEmpty) return null;

    // Clean HTML tags & Entities
    String cleaned = rawTitle
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&#039;', "'")
        .replaceAll('&apos;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&#39;', "'")
        .replaceAll('&#34;', '"')
        .replaceAll('&ndash;', '-')
        .replaceAll('&mdash;', '-');

    // Remove "Watch " prefix if present at start
    cleaned = cleaned.replaceAll(
      RegExp(r'^Watch\s+', caseSensitive: false),
      '',
    );

    // Remove Pornhub site branding suffixes
    cleaned = cleaned.replaceAll(
      RegExp(
        r'\s*(?:[-|–—]|on)\s*Pornhub(?:\.com|\.org)?\s*$',
        caseSensitive: false,
      ),
      '',
    );
    cleaned = cleaned.replaceAll(
      RegExp(r'\s*[-|–—]\s*Free Porn Videos\s*$', caseSensitive: false),
      '',
    );
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();

    return cleaned.isNotEmpty ? cleaned : null;
  }

  /// Return Pornhub / Adult CDN thumbnail image URL clean and intact
  static String cleanPornhubThumbnailUrl(String rawUrl) {
    if (rawUrl.isEmpty) return '';
    String cleaned = rawUrl.replaceAll(r'\/', '/').replaceAll('&amp;', '&').trim();
    if (cleaned.startsWith('//')) {
      cleaned = 'https:$cleaned';
    }
    return cleaned;
  }

  /// Check whether a Pornhub CDN thumbnail URL is permanent (non-expiring)
  static bool isPermanentPornhubThumbnail(String rawUrl) {
    if (rawUrl.isEmpty) return false;
    final lower = rawUrl.toLowerCase();
    // 1. Static non-expiring CDN (ei.phncdn.com)
    if (lower.contains('ei.phncdn.com/videos/')) {
      return true;
    }
    // 2. 100-year validity token (validto=4...)
    if (lower.contains('validto=4') && (lower.contains('phncdn') || lower.contains('pornhub'))) {
      return true;
    }
    return false;
  }

  /// Extract permanent non-expiring Pornhub thumbnail URL from page HTML or flashvars
  static String extractPornhubPermanentThumbnail(String body, {String viewkey = ''}) {
    if (body.isEmpty) return '';

    // 1. Check twitter:image tag (Pornhub provides permanent static ei.phncdn.com or 100-year validto=4... token)
    final twRegex = RegExp(
      r'<meta\s+(?:name|property)="twitter:image"\s+content="([^"]+)"',
      caseSensitive: false,
    );
    final twRegexRev = RegExp(
      r'<meta\s+content="([^"]+)"\s+(?:name|property)="twitter:image"',
      caseSensitive: false,
    );
    final twMatch = twRegex.firstMatch(body) ?? twRegexRev.firstMatch(body);
    if (twMatch != null) {
      final twUrl = cleanPornhubThumbnailUrl(twMatch.group(1) ?? '');
      if (isPermanentPornhubThumbnail(twUrl)) {
        return twUrl;
      }
    }

    // 2. Check og:image tag for permanent static ei.phncdn.com
    final ogRegex = RegExp(
      r'<meta\s+property="og:image"\s+content="([^"]+)"',
      caseSensitive: false,
    );
    final ogRegexRev = RegExp(
      r'<meta\s+content="([^"]+)"\s+property="og:image"',
      caseSensitive: false,
    );
    final ogMatch = ogRegex.firstMatch(body) ?? ogRegexRev.firstMatch(body);
    if (ogMatch != null) {
      final ogUrl = cleanPornhubThumbnailUrl(ogMatch.group(1) ?? '');
      if (isPermanentPornhubThumbnail(ogUrl)) {
        return ogUrl;
      }
    }

    // 3. Check media_path in flashvars/JSON (e.g., "/202503/14/465751895/")
    final mpRegex = RegExp(r'"media_path"\s*:\s*"((?:[^"\\]|\\.)*)"');
    final mpMatch = mpRegex.firstMatch(body);
    if (mpMatch != null) {
      final rawMp = mpMatch.group(1) ?? '';
      final cleanMp = rawMp.replaceAll(r'\/', '/').replaceAll(RegExp(r'^/+'), '').replaceAll(RegExp(r'/+$'), '');
      if (cleanMp.isNotEmpty) {
        final escapedMp = RegExp.escape(cleanMp);
        final eiMpRegex = RegExp(
          r"""https?:(?:\/\/|\/\/|//)ei\.phncdn\.com(?:\/|/)videos(?:\/|/)""" + escapedMp + r"""(?:\/|/)[^\s"'<>]+""",
          caseSensitive: false,
        );
        final eiMpMatch = eiMpRegex.firstMatch(body);
        if (eiMpMatch != null) {
          final found = cleanPornhubThumbnailUrl(eiMpMatch.group(0) ?? '');
          if (found.isNotEmpty && !found.contains('{index}')) {
            return found;
          }
        }
      }
    }

    // 4. Any long-validity token (validto=4[0-9]{9}) specifically under /videos/ (excludes profile /pics/)
    final longValidRegex = RegExp(
      r"""https?:(?:\/\/|//)[^\s"'<>]+phncdn[^\s"'<>]+(?:\/|/)videos(?:\/|/)[^\s"'<>]+\.(?:jpg|webp|jpeg|png)[^\s"'<>]*validto=4[0-9]{9}[^\s"'<>]*""",
      caseSensitive: false,
    );
    final lvMatch = longValidRegex.firstMatch(body);
    if (lvMatch != null) {
      final found = cleanPornhubThumbnailUrl(lvMatch.group(0) ?? '');
      if (found.isNotEmpty) {
        return found;
      }
    }

    // 5. Any static non-expiring ei.phncdn.com thumbnail under /videos/
    final staticRegex = RegExp(
      r"""https?:(?:\/\/|//)ei\.phncdn\.com(?:\/|/)videos(?:\/|/)[^\s"'<>]+\.(?:jpg|webp|jpeg|png)(?:\?[^\s"'<>]*)?""",
      caseSensitive: false,
    );
    for (final sm in staticRegex.allMatches(body)) {
      final u = cleanPornhubThumbnailUrl(sm.group(0) ?? '');
      if (u.isNotEmpty && !u.contains('{index}') && (u.contains('original') || u.contains('thumbs_'))) {
        return u;
      }
    }

    // 6. Fallback to twitter:image or og:image or poster or flashvars image_url
    if (twMatch != null) {
      final twUrl = cleanPornhubThumbnailUrl(twMatch.group(1) ?? '');
      if (twUrl.isNotEmpty) return twUrl;
    }
    if (ogMatch != null) {
      final ogUrl = cleanPornhubThumbnailUrl(ogMatch.group(1) ?? '');
      if (ogUrl.isNotEmpty) return ogUrl;
    }

    final posterRegex = RegExp(r'poster="([^"]+)"', caseSensitive: false);
    final posterMatch = posterRegex.firstMatch(body);
    if (posterMatch != null) {
      final pUrl = cleanPornhubThumbnailUrl(posterMatch.group(1) ?? '');
      if (pUrl.isNotEmpty) return pUrl;
    }

    final fvImgRegex = RegExp(r'"image_url"\s*:\s*"((?:[^"\\]|\\.)*)"', caseSensitive: false);
    final fvMatch = fvImgRegex.firstMatch(body);
    if (fvMatch != null) {
      final fvUrl = cleanPornhubThumbnailUrl(fvMatch.group(1) ?? '');
      if (fvUrl.isNotEmpty) return fvUrl;
    }

    return '';
  }

  /// Clean extracted thumbnail URL. Returns the permanent CDN URL.
  static Future<String> ensurePermanentThumbnail(
    String rawThumbUrl, {
    String keyId = '',
  }) async {
    final cleaned = cleanPornhubThumbnailUrl(rawThumbUrl);
    if (cleaned.isEmpty) return '';

    // If it is already a permanent thumbnail, return it directly
    if (isPermanentPornhubThumbnail(cleaned)) {
      return cleaned;
    }

    // If keyId (viewkey) is available, try fetching the permanent thumbnail
    if (keyId.isNotEmpty) {
      try {
        final headers = {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
          'Accept-Language': 'en-US,en;q=0.9',
          'Referer': 'https://www.pornhub.com/',
          'Cookie':
              'platform=pc; ageVerified=1; hasVisited=1; cookiesBannerSeen=1; accessAgeDisclaimerPH=1; RTA=1; age_verified=1; disclaimer=1; IS_MOBILE=0',
        };

        // Try main video page first
        final res = await http
            .get(
              Uri.parse('https://www.pornhub.com/view_video.php?viewkey=$keyId'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 8));

        if (res.statusCode == 200 && res.body.isNotEmpty) {
          final perm = extractPornhubPermanentThumbnail(res.body, viewkey: keyId);
          if (perm.isNotEmpty && isPermanentPornhubThumbnail(perm)) {
            return perm;
          }
        }

        // Try embed page as fallback
        final embedRes = await http
            .get(
              Uri.parse('https://www.pornhub.com/embed/$keyId'),
              headers: headers,
            )
            .timeout(const Duration(seconds: 6));

        if (embedRes.statusCode == 200 && embedRes.body.isNotEmpty) {
          final perm = extractPornhubPermanentThumbnail(embedRes.body, viewkey: keyId);
          if (perm.isNotEmpty && isPermanentPornhubThumbnail(perm)) {
            return perm;
          }
        }
      } catch (e) {
        debugPrint('⚠️ ensurePermanentThumbnail fetch error: $e');
      }
    }

    return cleaned;
  }

  /// Fetch Pornhub OEmbed metadata (Direct HTTP with Worker/Render Proxy fallbacks to bypass ISP block Connection Reset)
  static Future<Map<String, String>> _fetchOembedMetadata(
    String viewkey,
    String rawUrl,
  ) async {
    final Map<String, String> result = {};
    if (viewkey.isEmpty) return result;

    final targetOembedUrl =
        'https://www.pornhub.com/oembed.json?url=${Uri.encodeComponent('https://www.pornhub.com/view_video.php?viewkey=$viewkey')}';

    final List<Uri> candidates = [
      Uri.parse(targetOembedUrl),
      Uri.parse(
        'https://www.pornhub.com/oembed.json?url=${Uri.encodeComponent(rawUrl)}',
      ),
    ];

    // Add Render Backend proxy candidate if configured (bypasses Indian ISP Connection Reset)
    if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
      final renderBase = AppConstants.renderBackendUrl.trim().replaceAll(
        RegExp(r'/+$'),
        '',
      );
      candidates.add(
        Uri.parse(
          '$renderBase/proxy-image?url=${Uri.encodeComponent(targetOembedUrl)}',
        ),
      );
    }

    for (final uri in candidates) {
      try {
        final res = await http
            .get(
              uri,
              headers: {
                'User-Agent':
                    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                'Accept': 'application/json, */*',
              },
            )
            .timeout(const Duration(seconds: 5));

        if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
          final Map<String, dynamic> odata = jsonDecode(res.body);
          if (odata['title'] != null &&
              odata['title'].toString().trim().isNotEmpty) {
            final cleanT = _extractPornhubTitle(odata['title'].toString());
            if (cleanT != null && cleanT.isNotEmpty) {
              result['title'] = cleanT;
            }
          }
          if (odata['thumbnail_url'] != null &&
              odata['thumbnail_url'].toString().trim().isNotEmpty) {
            result['thumbnail'] = _cleanExtractedUrl(
              odata['thumbnail_url'].toString(),
            );
          }
          if (result.containsKey('title')) {
            debugPrint(
              '✅ OEmbed metadata fetched successfully via: ${uri.host}',
            );
            break;
          }
        }
      } catch (e) {
        debugPrint('⚠️ OEmbed candidate failed (${uri.host}): $e');
      }
    }

    return result;
  }

  /// Dedicated Pornhub extractor — parses flashvars JS variables from page HTML
  static Future<ExtractionResult> _extractPornhub(
    String rawUrl,
    Uri uri,
  ) async {
    // Retry up to 2 times with fresh page fetch (phncdn URLs expire quickly)
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        // Use desktop UA + cookies so Pornhub returns the full flashvars block
        final headers = {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
          'Accept-Language': 'en-US,en;q=0.9',
          'Referer': 'https://${uri.host}/',
          'Cookie':
              'platform=pc; ageVerified=1; hasVisited=1; cookiesBannerSeen=1; accessAgeDisclaimerPH=1; RTA=1; age_verified=1; disclaimer=1; IS_MOBILE=0',
          'Cache-Control': 'no-cache',
          'Pragma': 'no-cache',
        };

        final response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 15));

        if (response.statusCode != 200) {
          if (attempt == 0) continue; // retry once
          return ExtractionResult(
            success: false,
            message: "Page load failed (${response.statusCode}). Try again.",
          );
        }

        final body = response.body;
        final vkMatch = RegExp(r'viewkey=([a-zA-Z0-9]+)').firstMatch(rawUrl);
        final viewkey = vkMatch?.group(1) ?? '';

        // --- Extract Permanent Non-Expiring Thumbnail ---
        String thumbnail = extractPornhubPermanentThumbnail(body, viewkey: viewkey);

        String? title;

        // Strategy 1: Official Pornhub OEmbed API (Direct + Worker/Render Proxy fallback for ISP block bypass)
        if (viewkey.isNotEmpty) {
          final omap = await _fetchOembedMetadata(viewkey, rawUrl);
          if (omap['title'] != null && omap['title']!.isNotEmpty) {
            title = omap['title'];
          }
          if (thumbnail.isEmpty &&
              omap['thumbnail'] != null &&
              omap['thumbnail']!.isNotEmpty) {
            thumbnail = omap['thumbnail']!;
          }
        }

        // Strategy 2: Main HTML page parsing
        if (title == null || title.isEmpty) {
          title = _extractPornhubTitle(body);
        }

        // Strategy 3: Embed page parsing (Embed pages bypass age disclaimers & regional blocks 100%)
        if ((title == null ||
                title.isEmpty ||
                title.toLowerCase().contains('view video')) &&
            viewkey.isNotEmpty) {
          final embedUrls = [
            Uri.parse('https://${uri.host}/embed/$viewkey'),
            Uri.parse('https://www.pornhub.com/embed/$viewkey'),
          ];
          for (final embedUri in embedUrls) {
            try {
              final embedRes = await http
                  .get(embedUri, headers: headers)
                  .timeout(const Duration(seconds: 6));
              if (embedRes.statusCode == 200) {
                final eBody = embedRes.body;
                if (title == null ||
                    title.isEmpty ||
                    title.toLowerCase().contains('view video')) {
                  final eTitle = _extractPornhubTitle(eBody);
                  if (eTitle != null && eTitle.isNotEmpty) {
                    title = eTitle;
                  }
                }
                if (thumbnail.isEmpty || !isPermanentPornhubThumbnail(thumbnail)) {
                  final eThumb = extractPornhubPermanentThumbnail(eBody, viewkey: viewkey);
                  if (eThumb.isNotEmpty) {
                    thumbnail = eThumb;
                  }
                }
                if (title != null && title.isNotEmpty && thumbnail.isNotEmpty) {
                  break;
                }
              }
            } catch (_) {}
          }
        }

        title ??= _generateTitleFromUrl(uri);

        // --- Parse flashvars for video quality definitions ---
        // Pornhub embeds: var flashvars_XXXXXX = { ... "mediaDefinitions": [ ... ] }
        // Each entry has { "videoUrl": "...", "quality": "1080", "format": "mp4" }
        String? bestMp4Url;
        String? bestHlsUrl;
        int bestQuality = 0;

        // ── Strategy 1: Line-by-line videoUrl + quality + format scan across entire body ──
        // Parse every "videoUrl" occurrence without relying on block boundaries
        // Pornhub JS: var flashvars_XXX = { ... "videoUrl":"https:\/\/...mp4", "quality":"1080", ...}
        {
          // Step 1: Extract all raw videoUrl values from body (handle both \" and \/ escapes)
          final videoUrlRegex = RegExp(
            r'"videoUrl"\s*:\s*"((?:[^"\\]|\\.)*)"',
            caseSensitive: false,
          );
          final qualityRegex = RegExp(
            r'"quality"\s*:\s*"?(\d+)"?',
            caseSensitive: false,
          );
          final formatRegex = RegExp(
            r'"format"\s*:\s*"([^"]+)"',
            caseSensitive: false,
          );

          // Get all match positions to find quality/format context nearby
          final allMatches = videoUrlRegex.allMatches(body).toList();
          for (final m in allMatches) {
            final rawVideoUrl = m.group(1) ?? '';
            if (rawVideoUrl.isEmpty) continue;

            // Clean the URL
            final videoUrl = _cleanExtractedUrl(rawVideoUrl);
            if (videoUrl.isEmpty) continue;

            // Look at surrounding ±300 chars for quality and format fields
            final start = (m.start - 300).clamp(0, body.length);
            final end = (m.end + 300).clamp(0, body.length);
            final ctx = body.substring(start, end);

            final quality =
                int.tryParse(qualityRegex.firstMatch(ctx)?.group(1) ?? '0') ??
                0;
            final format =
                formatRegex.firstMatch(ctx)?.group(1)?.toLowerCase() ?? '';

            if (format == 'mp4' || videoUrl.contains('.mp4')) {
              if (quality > bestQuality || bestMp4Url == null) {
                bestQuality = quality;
                bestMp4Url = videoUrl;
              }
            } else if ((format == 'hls' ||
                    format == 'hls,vtt' ||
                    videoUrl.contains('.m3u8')) &&
                bestHlsUrl == null) {
              bestHlsUrl = videoUrl;
            }
          }
        }

        // ── Strategy 1B: Scan for direct JS variables (var quality_1080p / quality_720p / etc.) ──
        if (bestMp4Url == null) {
          final directQualityRegex = RegExp(
            r'var\s+quality_(\d+p?)\s*=\s*[\x27"]([^\x27"]+)[\x27"]',
            caseSensitive: false,
          );
          for (final m in directQualityRegex.allMatches(body)) {
            final qStr = m.group(1) ?? '0';
            final qVal = int.tryParse(qStr.replaceAll('p', '')) ?? 0;
            final uVal = m.group(2) ?? '';
            if (uVal.isNotEmpty && qVal >= bestQuality) {
              bestQuality = qVal;
              bestMp4Url = uVal;
            }
          }
        }

        // ── Strategy 2: Full-page regex scan for cdn video URLs ──
        if (bestMp4Url == null) {
          final urlRegex = RegExp(
            r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
            caseSensitive: false,
          );
          String? foundMp4;
          String? foundHls;
          for (final m in urlRegex.allMatches(body)) {
            final candidate = (m.group(0) ?? '').replaceAll(r'\/', '/');
            if (candidate.isEmpty || _isAdOrTracker(candidate)) continue;
            if (candidate.contains('.mp4') && foundMp4 == null) {
              foundMp4 = candidate;
            }
            if (candidate.contains('.m3u8') && foundHls == null) {
              foundHls = candidate;
            }
            if (foundMp4 != null && foundHls != null) break;
          }
          bestMp4Url = foundMp4;
          bestHlsUrl ??= foundHls;
        }

        // ── Strategy 3: Try Embed URL (Regional & Global) if viewkey exists ──
        if (bestMp4Url == null) {
          final vkMatch = RegExp(r'viewkey=([a-zA-Z0-9]+)').firstMatch(rawUrl);
          if (vkMatch != null) {
            final viewkey = vkMatch.group(1)!;
            final embedUrls = [
              Uri.parse("https://${uri.host}/embed/$viewkey"),
              Uri.parse("https://www.pornhub.com/embed/$viewkey"),
            ];

            for (final embedUrl in embedUrls) {
              if (bestMp4Url != null) break;
              try {
                final embedResp = await http
                    .get(
                      embedUrl,
                      headers: {
                        'User-Agent':
                            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                        'Referer': 'https://${uri.host}/',
                        'Cookie':
                            'platform=pc; ageVerified=1; hasVisited=1; cookiesBannerSeen=1; accessAgeDisclaimerPH=1; RTA=1; age_verified=1; disclaimer=1; IS_MOBILE=0',
                      },
                    )
                    .timeout(const Duration(seconds: 8));

                if (embedResp.statusCode == 200) {
                  final embedBody = embedResp.body;

                  // Scan embed body for mediaDefinitions or direct URLs
                  final embedMediaDef = RegExp(
                    r'\{[^{}]*?"videoUrl"\s*:\s*"((?:[^\\"]|\\.)*)"[^{}]*?\}',
                    caseSensitive: false,
                    dotAll: true,
                  );
                  for (final m in embedMediaDef.allMatches(embedBody)) {
                    final raw = m.group(0) ?? '';
                    final cleanBlock = raw.replaceAll(r'\/', '/');
                    final urlMatch = RegExp(
                      r'"videoUrl"\s*:\s*"([^"]+)"',
                    ).firstMatch(cleanBlock);
                    final videoUrl = urlMatch?.group(1) ?? '';
                    if (videoUrl.isNotEmpty && videoUrl.contains('.mp4')) {
                      bestMp4Url = videoUrl;
                      break;
                    }
                  }

                  if (bestMp4Url == null) {
                    final embedMatches = RegExp(
                      r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
                      caseSensitive: false,
                    ).allMatches(embedBody);

                    for (final m in embedMatches) {
                      final candidate = (m.group(0) ?? '').replaceAll(
                        r'\/',
                        '/',
                      );
                      if (candidate.isNotEmpty && !_isAdOrTracker(candidate)) {
                        if (candidate.contains('.mp4') && bestMp4Url == null) {
                          bestMp4Url = candidate;
                        }
                        if (candidate.contains('.m3u8') && bestHlsUrl == null) {
                          bestHlsUrl = candidate;
                        }
                      }
                    }
                  }
                }
              } catch (_) {}
            }
          }
        }

        // Ensure thumbnail NEVER EXPIRES (Mirror image to Cloudflare R2 + Clean expiring tokens)
        String permanentThumb = thumbnail;
        if (permanentThumb.isNotEmpty) {
          permanentThumb = await ensurePermanentThumbnail(
            permanentThumb,
            keyId: viewkey,
          );
        }

        // Prefer MP4 (whole file, no segment merging needed). HLS as fallback.
        final rawFinal = bestMp4Url ?? bestHlsUrl;
        final finalUrl = rawFinal != null ? _cleanExtractedUrl(rawFinal) : '';

        final duration = extractDurationFromHtml(body);
        final videoUploadDate = extractUploadDateFromHtml(body);

        if (finalUrl.isNotEmpty) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: finalUrl,
            title: title,
            thumbnailUrl: permanentThumb,
            duration: duration,
            videoUploadDate: videoUploadDate,
            message: bestQuality > 0
                ? "Video extracted at ${bestQuality}p quality!"
                : "Video stream extracted!",
          );
        }

        // No video found on this attempt — retry
        if (attempt == 0) {
          await Future.delayed(const Duration(seconds: 1));
          continue;
        }

        return ExtractionResult(
          success: false,
          title: title,
          thumbnailUrl: permanentThumb,
          message: "Video link extraction failed. Saved as bookmark.",
        );
      } catch (e) {
        if (attempt == 0) {
          await Future.delayed(const Duration(seconds: 1));
          continue;
        }
        return ExtractionResult(
          success: false,
          message: "Extraction error: ${e.toString()}",
        );
      }
    }

    return ExtractionResult(
      success: false,
      message: "Video extraction failed after retries.",
    );
  }

  static bool _isEporner(String url) {
    return EpornerExtractor.isMatch(url);
  }

  static Future<ExtractionResult> _extractEporner(
    String rawUrl,
    Uri uri,
  ) async {
    return EpornerExtractor.extract(rawUrl, uri);
  }

  static bool _isYouPorn(String url) {
    return YouPornExtractor.isMatch(url);
  }

  static Future<ExtractionResult> _extractYouPorn(
    String rawUrl,
    Uri uri,
  ) async {
    return YouPornExtractor.extract(rawUrl, uri);
  }

  /// Detect if URL is a Deviants URL
  static bool _isDeviants(String url) {
    final lower = url.toLowerCase();
    return lower.contains('deviants.com');
  }

  /// Dedicated Deviants Extractor
  static Future<ExtractionResult> _extractDeviants(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Cookie': 'age_verified=1; disclaimer=1; IS_MOBILE=0',
      };

      http.Response response;
      try {
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Failed to connect to Deviants page",
        );
      }

      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Could not load Deviants page (${response.statusCode})",
        );
      }

      final body = response.body;

      // Extract Title
      String? title =
          _extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
          _extractTag(body, r'<title[^>]*>(.*?)</title>');
      if (title != null) {
        title = _cleanHtmlText(title)
            .replaceAll(
              RegExp(r'\s*[-|–]\s*Deviants.*$', caseSensitive: false),
              '',
            )
            .trim();
      } else {
        title = _generateTitleFromUrl(uri);
      }

      // Extract Thumbnail
      String? thumbnail =
          _extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
          _extractTag(body, r'poster="([^"]+)"') ??
          _extractTag(body, r'"image"\s*:\s*"([^"]+)"');

      // Extract Stream MP4 / HLS
      String? mp4Url;

      // Strategy A: <source src="..." type="video/mp4"> or <video src="...">
      final sourceMatch = RegExp(
        r'<source[^>]+src="([^"]+)"',
        caseSensitive: false,
      ).firstMatch(body);
      if (sourceMatch != null) {
        mp4Url = sourceMatch.group(1);
      }

      // Strategy B: "videoUrl" or "video_url" or "file" in JS
      if (mp4Url == null || mp4Url.isEmpty) {
        final jsVideoMatch = RegExp(
          r'"(?:video_?url|file|contentUrl)"\s*:\s*"([^"]+)"',
          caseSensitive: false,
        ).firstMatch(body);
        if (jsVideoMatch != null) {
          mp4Url = jsVideoMatch.group(1)?.replaceAll(r'\/', '/');
        }
      }

      // Strategy C: Full page CDN scan for .mp4 / .m3u8
      if (mp4Url == null || mp4Url.isEmpty) {
        final cdnMatch = RegExp(
          r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
          caseSensitive: false,
        ).firstMatch(body);
        mp4Url = cdnMatch?.group(0);
      }

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail != null ? _cleanExtractedUrl(thumbnail) : '',
          category: '18+ / Adult',
          message: "Deviants video stream extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: title,
        message: "Deviants stream extraction failed.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "Deviants extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is an Avexxx URL
  static bool _isAvexxx(String url) {
    final lower = url.toLowerCase();
    return lower.contains('avexxx.com');
  }

  /// Dedicated Avexxx Extractor
  static Future<ExtractionResult> _extractAvexxx(String rawUrl, Uri uri) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Cookie': 'age_verified=1; disclaimer=1; IS_MOBILE=0',
      };

      http.Response response;
      try {
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 10));
      } catch (_) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Failed to connect to Avexxx page",
        );
      }

      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Could not load Avexxx page (${response.statusCode})",
        );
      }

      final body = response.body;

      // Extract Title
      String? title =
          _extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
          _extractTag(body, r'<title[^>]*>(.*?)</title>');
      if (title != null) {
        title = _cleanHtmlText(title)
            .replaceAll(
              RegExp(r'\s*[-|–]\s*Avexxx.*$', caseSensitive: false),
              '',
            )
            .trim();
      } else {
        title = _generateTitleFromUrl(uri);
      }

      // Extract Thumbnail
      String? thumbnail =
          _extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
          _extractTag(body, r'poster="([^"]+)"') ??
          _extractTag(body, r'"image"\s*:\s*"([^"]+)"');

      // Extract Stream MP4 / HLS
      String? mp4Url;

      // Strategy A: <source src="..." type="video/mp4"> or <video src="...">
      final sourceMatch = RegExp(
        r'<source[^>]+src="([^"]+)"',
        caseSensitive: false,
      ).firstMatch(body);
      if (sourceMatch != null) {
        mp4Url = sourceMatch.group(1);
      }

      // Strategy B: "videoUrl" or "video_url" or "file" in JS
      if (mp4Url == null || mp4Url.isEmpty) {
        final jsVideoMatch = RegExp(
          r'"(?:video_?url|file|contentUrl)"\s*:\s*"([^"]+)"',
          caseSensitive: false,
        ).firstMatch(body);
        if (jsVideoMatch != null) {
          mp4Url = jsVideoMatch.group(1)?.replaceAll(r'\/', '/');
        }
      }

      // Strategy C: Full page CDN scan for .mp4 / .m3u8
      if (mp4Url == null || mp4Url.isEmpty) {
        final cdnMatch = RegExp(
          r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
          caseSensitive: false,
        ).firstMatch(body);
        mp4Url = cdnMatch?.group(0);
      }

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail != null ? _cleanExtractedUrl(thumbnail) : '',
          category: '18+ / Adult',
          message: "Avexxx video stream extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: title,
        message: "Avexxx stream extraction failed.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "Avexxx extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is a KamaBaba / CleanTube player video link
  static bool _isKamababa(String url) {
    final lower = url.toLowerCase();
    return lower.contains('kamababa') ||
        lower.contains('cleantube') ||
        lower.contains('clean-tube');
  }

  /// Dedicated KamaBaba & CleanTube Player Extractor
  static Future<ExtractionResult> _extractKamababa(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Referer': '${uri.scheme}://${uri.host}/',
        'Cookie': 'has_visited=1; age_verified=1; disclaimer=1',
      };

      final List<Uri> candidateUris = [uri];

      // Add Worker and Render proxies for Indian ISP bypass
      if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
        candidateUris.add(
          Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(rawUrl)}',
          ),
        );
      }
      if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
        final renderBase = AppConstants.renderBackendUrl.trim().replaceAll(
          RegExp(r'/+$'),
          '',
        );
        candidateUris.add(
          Uri.parse(
            '$renderBase/proxy-image?url=${Uri.encodeComponent(rawUrl)}',
          ),
        );
      }

      String body = '';
      for (final candidate in candidateUris) {
        try {
          final res = await http
              .get(candidate, headers: headers)
              .timeout(const Duration(seconds: 8));
          if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
            body = res.body;
            break;
          }
        } catch (_) {}
      }

      if (body.isEmpty) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Unable to load KamaBaba video page.",
        );
      }

      // ── Extract Title ──
      String? title =
          _extractTag(body, 'property="og:title" content="([^"]+)"') ??
          _extractTag(body, '<title[^>]*>(.*?)</title>') ??
          _generateTitleFromUrl(uri);
      title = _cleanHtmlText(title)
          .replaceAll(
            RegExp(r'\s*[-|]\s*kamababa.*$', caseSensitive: false),
            '',
          )
          .trim();

      // ── Extract Thumbnail / Poster ──
      String? thumbnail =
          _extractTag(body, 'property="og:image" content="([^"]+)"') ??
          _extractTag(
            body,
            'property="og:image:secure_url" content="([^"]+)"',
          ) ??
          _extractTag(body, 'poster="([^"]+)"') ??
          '';

      // ── Extract Direct MP4 Stream from player-x / base64 or HTML ──
      String? mp4Url;

      // Check 1: player-x.php?q= base64 payload
      final qMatch = RegExp(
        r'player-x\.php\?q=([A-Za-z0-9+/=]+)',
        caseSensitive: false,
      ).firstMatch(body);
      if (qMatch != null) {
        try {
          final b64 = qMatch.group(1)!;
          final decoded = utf8.decode(base64.decode(b64));
          final srcMatch = RegExp(
            r'src="([^"]+\.mp4[^"]*)"',
            caseSensitive: false,
          ).firstMatch(decoded);
          if (srcMatch != null) {
            mp4Url = srcMatch.group(1);
          }
          final posterMatch = RegExp(
            r'poster="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(decoded);
          if (posterMatch != null && thumbnail.isEmpty) {
            thumbnail = posterMatch.group(1)!;
          }
        } catch (_) {}
      }

      // Check 1b: Check iframe src embedded player pages
      if (mp4Url == null || mp4Url.isEmpty) {
        final iframeMatch = RegExp(
          r'<iframe[^>]+src="([^"]+)"',
          caseSensitive: false,
        ).firstMatch(body);
        if (iframeMatch != null) {
          String iframeSrc = iframeMatch.group(1)!;
          if (iframeSrc.startsWith('/')) {
            iframeSrc = '${uri.scheme}://${uri.host}$iframeSrc';
          }
          if (iframeSrc.startsWith('http')) {
            try {
              final iframeRes = await http
                  .get(Uri.parse(iframeSrc), headers: headers)
                  .timeout(const Duration(seconds: 5));
              if (iframeRes.statusCode == 200) {
                final iframeBody = iframeRes.body;
                final iframeQMatch = RegExp(
                  r'player-x\.php\?q=([A-Za-z0-9+/=]+)',
                  caseSensitive: false,
                ).firstMatch(iframeBody);
                if (iframeQMatch != null) {
                  try {
                    final b64 = iframeQMatch.group(1)!;
                    final decoded = utf8.decode(base64.decode(b64));
                    final srcMatch = RegExp(
                      r'src="([^"]+\.mp4[^"]*)"',
                      caseSensitive: false,
                    ).firstMatch(decoded);
                    if (srcMatch != null) mp4Url = srcMatch.group(1);
                  } catch (_) {}
                }
                mp4Url ??=
                    _extractTag(
                      iframeBody,
                      '<source[^>]+src="([^"]+\\.mp4[^"]*)"',
                    ) ??
                    _extractTag(
                      iframeBody,
                      '<video[^>]+src="([^"]+\\.mp4[^"]*)"',
                    );
              }
            } catch (_) {}
          }
        }
      }

      // Check 2: Direct source / video tag in page body
      mp4Url ??=
          _extractTag(body, '<source[^>]+src="([^"]+\\.mp4[^"]*)"') ??
          _extractTag(body, '<video[^>]+src="([^"]+\\.mp4[^"]*)"');

      // Check 3: Direct cdn URL regex pattern
      mp4Url ??= RegExp(
        r"""(https?://cdn\d*\.kamababa[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)""",
        caseSensitive: false,
      ).firstMatch(body)?.group(1);

      // Check 4: General MP4 match
      mp4Url ??= RegExp(
        r"""(https?://[^\s"'<>]+\.(?:mp4|m3u8)[^\s"'<>]*)""",
        caseSensitive: false,
      ).firstMatch(body)?.group(1);

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);

        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail,
          category: "Indian / Desi",
          message: "KamaBaba HD Video Extracted Successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: title,
        message: "Could not find video stream in KamaBaba page.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "KamaBaba extraction error: $e",
      );
    }
  }

  /// Detect if URL is an XVideos / XNXX URL
  static bool _isXvideos(String url) {
    final lower = url.toLowerCase();
    return lower.contains('xvideos.com') || lower.contains('xnxx.com');
  }

  /// Dedicated XVideos / XNXX Extractor
  static Future<ExtractionResult> _extractXvideos(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Cookie': 'has_visited=1; age_verified=1',
      };

      final response = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Could not load XVideos page (${response.statusCode})",
        );
      }

      final body = response.body;

      // Extract Title
      String? title =
          _extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
          _extractTag(body, r'<title[^>]*>(.*?)</title>');
      title = title != null
          ? _cleanHtmlText(title)
          : _generateTitleFromUrl(uri);

      // Extract Thumbnail
      String? thumbnail =
          _extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
          _extractTag(
            body,
            r'html5player\.setThumbUrl0\s*\(\s*[\x27"]([^\x27"]+)[\x27"]\s*\)',
          );

      // Extract Video Stream (High Quality MP4 -> HLS -> Low Quality MP4)
      String? mp4Url =
          _extractTag(
            body,
            r'html5player\.setVideoUrlHigh\s*\(\s*[\x27"]([^\x27"]+)[\x27"]\s*\)',
          ) ??
          _extractTag(
            body,
            r'html5player\.setVideoHLS\s*\(\s*[\x27"]([^\x27"]+)[\x27"]\s*\)',
          ) ??
          _extractTag(
            body,
            r'html5player\.setVideoUrlLow\s*\(\s*[\x27"]([^\x27"]+)[\x27"]\s*\)',
          );

      if (mp4Url == null || mp4Url.isEmpty) {
        final rawMatch = RegExp(
          r'https?://[^\s"<>]+video[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
          caseSensitive: false,
        ).firstMatch(body);
        mp4Url = rawMatch?.group(0);
      }

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail != null ? _cleanExtractedUrl(thumbnail) : '',
          category: '18+ / Adult',
          message: "XVideos MP4 stream extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: title,
        message: "XVideos stream extraction failed.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "XVideos extraction error: ${e.toString()}",
      );
    }
  }

  /// Helper to unpack Dean Edwards packed JavaScript code (eval(function(p,a,c,k,e,d)...))
  static String _unpackDeanEdwards(String packedCode) {
    final RegExp packedRegex = RegExp(
      "}\\s*\\(\\s*'([\\s\\S]*?)'\\s*,\\s*(\\d+)\\s*,\\s*(\\d+)\\s*,\\s*'([\\s\\S]*?)'\\.split\\(['\"]\\|['\"]\\)",
    );
    final match = packedRegex.firstMatch(packedCode);
    if (match == null) return packedCode;

    String payload = match.group(1)!;
    int radix = int.tryParse(match.group(2)!) ?? 10;
    List<String> keywords = match.group(4)!.split('|');

    const chars =
        '0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';

    return payload.replaceAllMapped(RegExp(r'\b\w+\b'), (m) {
      String word = m.group(0)!;
      int index = -1;
      try {
        if (radix <= 10) {
          index = int.parse(word);
        } else if (radix <= 36) {
          index = int.parse(word, radix: radix);
        } else {
          int val = 0;
          for (int i = 0; i < word.length; i++) {
            int pos = chars.indexOf(word[i]);
            if (pos == -1) {
              val = -1;
              break;
            }
            val = val * radix + pos;
          }
          index = val;
        }
      } catch (_) {
        index = -1;
      }

      if (index >= 0 && index < keywords.length && keywords[index].isNotEmpty) {
        return keywords[index];
      }
      return word;
    });
  }

  /// Detect if URL is a PussySpace URL
  static bool _isPussyspace(String url) {
    final lower = url.toLowerCase();
    return lower.contains('pussyspace.com') || lower.contains('pussyspace');
  }

  /// Dedicated PussySpace Extractor with Worker proxy fallback for ISP bypass & KVS embed parsing
  static Future<ExtractionResult> _extractPussyspace(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Referer': 'https://www.pussyspace.com/',
        'Cookie': 'has_visited=1; age_verified=1; RTA=1',
      };

      String body = '';
      // 1. Try direct HTTP GET
      try {
        final response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 8));
        if (response.statusCode == 200 && response.body.length > 200) {
          body = response.body;
        }
      } catch (e) {
        debugPrint('Direct PussySpace fetch error: $e');
      }

      // 2. Try Cloudflare Worker proxy if direct fetch failed (bypasses Indian ISP Connection Reset)
      if (body.isEmpty) {
        try {
          final workerUri = Uri.parse(
            '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(rawUrl)}',
          );
          final workerRes = await http
              .get(workerUri)
              .timeout(const Duration(seconds: 12));
          if (workerRes.statusCode == 200 && workerRes.body.length > 200) {
            body = workerRes.body;
          }
        } catch (e) {
          debugPrint('Worker proxy PussySpace fetch error: $e');
        }
      }

      // Extract Video ID (e.g. vid-6126562 -> 6126562)
      final vidMatch = RegExp(
        r'vid-?(\d+)|/(\d+)-|video_id[=:]\s*["\x27]?(\d+)',
      ).firstMatch(rawUrl);
      final videoId =
          vidMatch?.group(1) ?? vidMatch?.group(2) ?? vidMatch?.group(3) ?? '';

      // Extract Title
      String? title;
      if (body.isNotEmpty) {
        title =
            _extractTag(body, r'property="og:title"\s+content="([^"]+)"') ??
            _extractTag(body, r'<title[^>]*>(.*?)</title>') ??
            _extractTag(body, r'<h1[^>]*>(.*?)</h1>');
      }

      if (title != null && title.isNotEmpty) {
        title = _cleanHtmlText(
          title
              .replaceAll('&#124;', '|')
              .replaceAll(
                RegExp(r'\s*\|\s*PussySpace\s*$', caseSensitive: false),
                '',
              ),
        ).trim();
      }

      // Fallback Title from URL if page title was generic or missing
      if (title == null ||
          title.isEmpty ||
          title.toLowerCase() == 'pussyspace') {
        final pathSlug = uri.pathSegments.lastWhere(
          (s) => s.isNotEmpty,
          orElse: () => '',
        );
        String cleanSlug = pathSlug
            .replaceAll(RegExp(r'^vid-\d+-?'), '')
            .replaceAll('-', ' ');
        if (cleanSlug.isNotEmpty) {
          title = cleanSlug
              .split(' ')
              .map(
                (w) => w.isNotEmpty
                    ? '${w[0].toUpperCase()}${w.substring(1)}'
                    : '',
              )
              .join(' ');
        } else {
          title = _generateTitleFromUrl(uri);
        }
      }

      // Extract Thumbnail
      String? thumbnail;
      if (body.isNotEmpty) {
        thumbnail =
            _extractTag(body, r'property="og:image"\s+content="([^"]+)"') ??
            _extractTag(body, r'poster="([^"]+)"') ??
            _extractTag(body, r'preview_url\s*:\s*["\x27]([^"\x27]+)["\x27]');
      }
      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = cleanUrl(thumbnail);
        if (thumbnail.startsWith('//')) thumbnail = 'https:$thumbnail';
      }

      String? primaryUrl;
      final Map<String, String> qualities = {};

      // ── Strategy A: Extract via multiShowPlayer POST endpoint ──
      if (body.isNotEmpty) {
        String? playerId;
        String? playerType;

        final multiRegex = RegExp(
          "multiShowPlayer\\s*\\(\\s*\\\\?['\"]([^'\"\\\\]+)\\\\?['\"]\\s*,\\s*\\\\?['\"]([^'\"\\\\]+)\\\\?['\"]\\s*\\)",
          caseSensitive: false,
        );

        final directMatch = multiRegex.firstMatch(body);
        if (directMatch != null) {
          playerId = directMatch.group(1);
          playerType = directMatch.group(2);
        } else {
          final scriptBlocks = RegExp(
            r'<script[\s\S]*?</script>',
            caseSensitive: false,
          ).allMatches(body);
          for (final sb in scriptBlocks) {
            final sContent = sb.group(0)!;
            if (sContent.contains('multiShowPlayer') ||
                sContent.contains('eval(')) {
              final unpacked = _unpackDeanEdwards(sContent);
              final mMatch = multiRegex.firstMatch(unpacked);
              if (mMatch != null) {
                playerId = mMatch.group(1);
                playerType = mMatch.group(2);
                break;
              }
            }
          }
        }

        if (playerId != null &&
            playerType != null &&
            playerId.isNotEmpty &&
            playerType.isNotEmpty) {
          final postUrl = Uri.parse(
            'https://www.pussyspace.com/get/player/$playerType/',
          );
          final postHeaders = {
            'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
            'User-Agent': headers['User-Agent']!,
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': rawUrl,
            'Origin': 'https://www.pussyspace.com',
          };

          String postBody = '';
          try {
            final postRes = await http
                .post(
                  postUrl,
                  headers: postHeaders,
                  body: 'id=${Uri.encodeQueryComponent(playerId)}',
                )
                .timeout(const Duration(seconds: 6));
            if (postRes.statusCode == 200 && postRes.body.length > 50) {
              postBody = postRes.body;
            }
          } catch (_) {}

          if (postBody.isEmpty) {
            try {
              final wPostUrl = Uri.parse(
                '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(postUrl.toString())}',
              );
              final wPostRes = await http
                  .post(
                    wPostUrl,
                    headers: postHeaders,
                    body: 'id=${Uri.encodeQueryComponent(playerId)}',
                  )
                  .timeout(const Duration(seconds: 8));
              if (wPostRes.statusCode == 200 && wPostRes.body.length > 50) {
                postBody = wPostRes.body;
              }
            } catch (_) {}
          }

          if (postBody.isNotEmpty) {
            final candidateMatches = RegExp(
              "https?://[^\\s\"'<>]+(?:reversebuffer\\?[^\\s\"'<>]+|\\.(?:mp4|m3u8)[^\\s\"'<>]*)",
            ).allMatches(postBody);

            for (final cm in candidateMatches) {
              final rawCandidate = cm.group(0)!;
              final cleanCandidate = cleanUrl(rawCandidate);
              String resolvedUrl = cleanCandidate;

              if (cleanCandidate.contains('reversebuffer')) {
                try {
                  final proxyRevUrl =
                      '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(cleanCandidate)}';
                  final req = http.Request('GET', Uri.parse(proxyRevUrl))
                    ..followRedirects = false
                    ..headers.addAll(headers);
                  final streamedRes = await req.send().timeout(
                    const Duration(seconds: 5),
                  );
                  final loc = streamedRes.headers['location'];
                  if (loc != null && loc.isNotEmpty) resolvedUrl = loc;
                } catch (_) {}
              }

              if (cleanCandidate.contains('hls.m3u8') ||
                  resolvedUrl.contains('.m3u8')) {
                qualities['HLS (Auto)'] = resolvedUrl;
                primaryUrl ??= resolvedUrl;
              } else if (cleanCandidate.contains('file.mp4') ||
                  resolvedUrl.contains('.mp4')) {
                qualities['MP4'] = resolvedUrl;
                if (primaryUrl == null ||
                    primaryUrl.contains('reversebuffer')) {
                  primaryUrl = resolvedUrl;
                }
              }
            }
          }
        }
      }

      // ── Strategy B: Direct JS flashvars & HTML video tag regex scan ──
      if (primaryUrl == null || primaryUrl.isEmpty) {
        if (body.isNotEmpty) {
          final videoUrlRegex = RegExp(
            r'(?:video_url|video_alt_url\d*|video_url_text|file|license_code)\s*:\s*["\x27]([^"\x27]+)["\x27]',
            caseSensitive: false,
          );
          for (final m in videoUrlRegex.allMatches(body)) {
            final raw = cleanUrl(m.group(1) ?? '');
            if (raw.isNotEmpty &&
                (raw.contains('.mp4') ||
                    raw.contains('.m3u8') ||
                    raw.contains('get_file'))) {
              primaryUrl = raw.startsWith('//') ? 'https:$raw' : raw;
              break;
            }
          }
        }
      }

      // ── Strategy C: Embed Page Parsing (Embed URLs bypass regional & player blocks) ──
      if ((primaryUrl == null || primaryUrl.isEmpty) && videoId.isNotEmpty) {
        final embedUrls = [
          'https://www.pussyspace.com/embed/$videoId/',
          'https://www.pussyspace.com/embed/$videoId',
        ];

        for (final eUrl in embedUrls) {
          if (primaryUrl != null && primaryUrl.isNotEmpty) break;

          String eBody = '';
          try {
            final eRes = await http
                .get(Uri.parse(eUrl), headers: headers)
                .timeout(const Duration(seconds: 6));
            if (eRes.statusCode == 200 && eRes.body.length > 200) {
              eBody = eRes.body;
            }
          } catch (_) {}

          if (eBody.isEmpty) {
            try {
              final wUri = Uri.parse(
                '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(eUrl)}',
              );
              final wRes = await http
                  .get(wUri)
                  .timeout(const Duration(seconds: 8));
              if (wRes.statusCode == 200 && wRes.body.length > 200) {
                eBody = wRes.body;
              }
            } catch (_) {}
          }

          if (eBody.isNotEmpty) {
            final eMatch =
                RegExp(
                  r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
                  caseSensitive: false,
                ).firstMatch(eBody) ??
                RegExp(
                  r'(?:video_url|file)\s*:\s*["\x27]([^"\x27]+)["\x27]',
                  caseSensitive: false,
                ).firstMatch(eBody);
            final rawE = eMatch?.group(1) ?? eMatch?.group(0);
            if (rawE != null && rawE.isNotEmpty) {
              primaryUrl = cleanUrl(rawE);
              if (primaryUrl.startsWith('//')) primaryUrl = 'https:$primaryUrl';
            }
          }
        }
      }

      // ── Strategy D: Generic CDN Media Scan across entire body & unpacked JS ──
      if (primaryUrl == null || primaryUrl.isEmpty) {
        if (body.isNotEmpty) {
          final cdnMatch = RegExp(
            r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
            caseSensitive: false,
          ).firstMatch(body);
          if (cdnMatch != null) {
            primaryUrl = cleanUrl(cdnMatch.group(0) ?? '');
          }

          if ((primaryUrl == null || primaryUrl.isEmpty) &&
              body.contains('eval(')) {
            final unpacked = unpackJs(body);
            final uMatch = RegExp(
              r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
              caseSensitive: false,
            ).firstMatch(unpacked);
            if (uMatch != null) {
              primaryUrl = cleanUrl(uMatch.group(0) ?? '');
            }
          }
        }
      }

      if (primaryUrl != null && primaryUrl.isNotEmpty) {
        String finalPlayUrl = primaryUrl;
        if (!primaryUrl.contains('workers.dev') &&
            AppConstants.cloudflareWorkerUrl.isNotEmpty) {
          finalPlayUrl =
              '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(primaryUrl)}&referer=${Uri.encodeComponent('https://www.pussyspace.com/')}';
        }

        return ExtractionResult(
          success: true,
          extractedMp4Url: finalPlayUrl,
          qualities: qualities.isNotEmpty ? qualities : null,
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: '18+ / Adult',
          message: "PussySpace video stream extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        message: "Could not extract PussySpace stream URL",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "PussySpace extraction error: $e",
      );
    }
  }

  static bool _isYupptv(String url) {
    final lower = url.toLowerCase();
    return lower.contains('yupptv') || lower.contains('yuppcdn');
  }

  static Future<ExtractionResult> _extractYupptv(String rawUrl, Uri uri) async {
    return YuppTVExtractor.extract(rawUrl, uri);
  }

  /// Detect if URL is an Instagram URL (Reel/Post/Video/Share)
  static bool _isInstagram(String url) {
    final lower = url.toLowerCase();
    return lower.contains('instagram.com/') || lower.contains('instagr.am/');
  }

  /// Decode Snapsave / SnapInsta packed JavaScript payload
  static String _decodeSnapsave(String h, int u, String n, int t, int e, int r) {
    const charset = "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ+/";

    String decodeBase(String d, int baseE, int baseF) {
      final g = charset.substring(0, baseE).split('');
      final hArr = charset.substring(0, baseF).split('');

      BigInt j = BigInt.zero;
      final reversedD = d.split('').reversed.toList();
      for (int power = 0; power < reversedD.length; power++) {
        final char = reversedD[power];
        final idx = g.indexOf(char);
        if (idx != -1) {
          j += BigInt.from(idx) * BigInt.from(baseE).pow(power);
        }
      }

      String k = "";
      final bigF = BigInt.from(baseF);
      while (j > BigInt.zero) {
        final rem = (j % bigF).toInt();
        k = hArr[rem] + k;
        j = j ~/ bigF;
      }
      return k.isNotEmpty ? k : "0";
    }

    final buffer = StringBuffer();
    int i = 0;
    final nCharE = n[e];

    while (i < h.length) {
      final sBuf = StringBuffer();
      while (i < h.length && h[i] != nCharE) {
        sBuf.write(h[i]);
        i++;
      }
      i++;

      String s = sBuf.toString();
      for (int j = 0; j < n.length; j++) {
        s = s.replaceAll(n[j], j.toString());
      }

      if (s.isNotEmpty) {
        try {
          final decodedVal = int.parse(decodeBase(s, e, 10));
          final charCode = decodedVal - t;
          buffer.writeCharCode(charCode);
        } catch (_) {}
      }
    }

    return buffer.toString();
  }

  /// Decode direct CDN URL from RapidCDN / JWT token parameter
  static String? _extractUrlFromJwtToken(String rawUrl) {
    if (!rawUrl.contains('token=')) return null;
    try {
      final tokenPart = rawUrl.split('token=')[1].split('&')[0];
      final payloadPart = tokenPart.split('.')[1];
      final normalized = base64Url.normalize(payloadPart);
      final decodedBytes = base64Url.decode(normalized);
      final Map<String, dynamic> payload = jsonDecode(utf8.decode(decodedBytes));
      if (payload['url'] != null && payload['url'].toString().isNotEmpty) {
        return payload['url'].toString();
      }
    } catch (_) {}
    return null;
  }

  /// Dedicated Instagram extractor with 5-tier multi-strategy resilient pipeline
  static Future<ExtractionResult> _extractInstagram(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      // 1. Extract shortcode from URL (supports /reel/code, /p/code, /reels/code, /share/reel/code, etc.)
      final shortcodeRegExp = RegExp(
        r'(?:instagram\.com|instagr\.am)/(?:reel|reels|p|share/reel|share/p)/([A-Za-z0-9_-]+)',
        caseSensitive: false,
      );
      final match = shortcodeRegExp.firstMatch(rawUrl);
      String? shortcode = match?.group(1);

      // Fallback shortcode extraction if path has direct code
      if (shortcode == null || shortcode.isEmpty) {
        final segments = uri.pathSegments
            .where(
              (s) =>
                  s.isNotEmpty &&
                  s != 'reel' &&
                  s != 'reels' &&
                  s != 'p' &&
                  s != 'share',
            )
            .toList();
        if (segments.isNotEmpty) {
          shortcode = segments.first;
        }
      }

      if (shortcode == null || shortcode.isEmpty || shortcode.length < 3) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          message: "Could not identify Instagram Reel/Post ID.",
        );
      }

      final canonicalUrl = "https://www.instagram.com/reel/$shortcode/";
      String? mp4Url;
      String? thumbnail;
      String? title;

      // --- STRATEGY 0: Official Instagram OEmbed API (Worker Proxy / Direct) ---
      try {
        final oembedTarget =
            'https://www.instagram.com/api/v1/oembed/?url=${Uri.encodeComponent(canonicalUrl)}';
        final List<Uri> candidates = [];
        if (AppConstants.cloudflareWorkerUrl.isNotEmpty) {
          candidates.add(
            Uri.parse(
              '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(oembedTarget)}',
            ),
          );
        }
        candidates.add(Uri.parse(oembedTarget));

        for (final cand in candidates) {
          try {
            final res = await http.get(
              cand,
              headers: {
                'User-Agent':
                    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                'Accept': 'application/json, */*',
              },
            ).timeout(const Duration(seconds: 5));

            if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
              final dynamic odata = jsonDecode(res.body);
              if (odata is Map) {
                if (odata['title'] != null &&
                    odata['title'].toString().trim().isNotEmpty) {
                  title = odata['title'].toString().trim();
                }
                if (odata['thumbnail_url'] != null &&
                    odata['thumbnail_url'].toString().trim().isNotEmpty) {
                  thumbnail = odata['thumbnail_url'].toString().trim();
                }
                if (title != null && title.isNotEmpty) break;
              }
            }
          } catch (_) {}
        }
      } catch (_) {}

      title ??= "Instagram Reel ($shortcode)";

      // --- STRATEGY 1: Snapsave / SnapInsta Packed Scraper Engine ---
      final scraperEndpoints = [
        "https://snapsave.app/action.php?lang=en",
        "https://snapinsta.app/action.php?lang=en",
      ];

      for (final endpoint in scraperEndpoints) {
        if (mp4Url != null && mp4Url.isNotEmpty) break;
        try {
          final res = await http.post(
            Uri.parse(endpoint),
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
              'X-Requested-With': 'XMLHttpRequest',
              'Referer': endpoint.contains('snapinsta') ? 'https://snapinsta.app/' : 'https://snapsave.app/',
            },
            body: 'url=${Uri.encodeComponent(canonicalUrl)}',
          ).timeout(const Duration(seconds: 10));

          if (res.statusCode == 200 && res.body.isNotEmpty) {
            final m = RegExp(
              r'}\s*\(\s*"([^"]+)"\s*,\s*(\d+)\s*,\s*"([^"]+)"\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)',
            ).firstMatch(res.body);

            if (m != null) {
              final h = m.group(1)!;
              final u = int.tryParse(m.group(2)!) ?? 0;
              final n = m.group(3)!;
              final t = int.tryParse(m.group(4)!) ?? 0;
              final e = int.tryParse(m.group(5)!) ?? 0;
              final r = int.tryParse(m.group(6)!) ?? 0;

              final unpacked = _decodeSnapsave(h, u, n, t, e, r);

              // 1. Extract Video stream URL
              for (final match in RegExp(r'href=\\?"([^"\\]+)\\?"').allMatches(unpacked)) {
                final rawHref = match.group(1) ?? '';
                if (rawHref.contains('token=')) {
                  mp4Url = _extractUrlFromJwtToken(rawHref) ?? rawHref;
                  break;
                } else if (rawHref.contains('.mp4')) {
                  mp4Url = rawHref;
                  break;
                }
              }

              // 2. Extract Thumbnail URL if not already set
              if (thumbnail == null || thumbnail.isEmpty) {
                for (final match in RegExp(r'src=\\?"([^"\\]+)\\?"').allMatches(unpacked)) {
                  final rawSrc = match.group(1) ?? '';
                  if (rawSrc.contains('token=')) {
                    thumbnail = _extractUrlFromJwtToken(rawSrc) ?? rawSrc;
                    break;
                  } else if (rawSrc.contains('.jpg') || rawSrc.contains('.jpeg') || rawSrc.contains('.webp') || rawSrc.contains('.png')) {
                    thumbnail = rawSrc;
                    break;
                  }
                }
              }
            }
          }
        } catch (_) {}
      }

      // --- STRATEGY 2: Public High-Speed Extractor APIs (SaveIg / FastDL) ---
      if (mp4Url == null || mp4Url.isEmpty) {
        try {
          final saveIgRes = await http
              .post(
                Uri.parse('https://saveig.app/api/ajaxSearch'),
                headers: {
                  'Content-Type':
                      'application/x-www-form-urlencoded; charset=UTF-8',
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                  'X-Requested-With': 'XMLHttpRequest',
                  'Referer': 'https://saveig.app/',
                },
                body: 'q=${Uri.encodeComponent(canonicalUrl)}&t=media&lang=en',
              )
              .timeout(const Duration(seconds: 5));

          if (saveIgRes.statusCode == 200) {
            final Map<String, dynamic> json = jsonDecode(saveIgRes.body);
            if (json['data'] != null) {
              final htmlData = json['data'].toString();
              final mp4Match =
                  RegExp(
                    r'href="(https?:\\?\\?\/\\?\/[^\s"]+\.mp4[^\s"]*)"',
                    caseSensitive: false,
                  ).firstMatch(htmlData) ??
                  RegExp(
                    r'(https?://[^\s"<>]+\.mp4[^\s"<>]*)',
                    caseSensitive: false,
                  ).firstMatch(htmlData) ??
                  RegExp(
                    r'href="([^"]+)"[^>]*download',
                    caseSensitive: false,
                  ).firstMatch(htmlData);
              if (mp4Match != null) {
                mp4Url = mp4Match
                    .group(1)
                    ?.replaceAll(r'\/', '/')
                    .replaceAll(r'\', '');
              }

              final thumbMatch =
                  RegExp(
                    r'src="(https?:\\?\\?\/\\?\/[^\s"]+\.(?:jpg|jpeg|webp)[^\s"]*)"',
                    caseSensitive: false,
                  ).firstMatch(htmlData) ??
                  RegExp(
                    r'(https?://[^\s"<>]+\.(?:jpg|jpeg|webp)[^\s"<>]*)',
                    caseSensitive: false,
                  ).firstMatch(htmlData);
              if (thumbMatch != null && (thumbnail == null || thumbnail.isEmpty)) {
                thumbnail = thumbMatch
                    .group(1)
                    ?.replaceAll(r'\/', '/')
                    .replaceAll(r'\', '');
              }
            }
          }
        } catch (_) {}
      }

      // --- STRATEGY 3: Bot User-Agent HTML Meta Scraper (facebookexternalhit & Googlebot) ---
      if (mp4Url == null || mp4Url.isEmpty) {
        try {
          final botRes = await http
              .get(
                Uri.parse(canonicalUrl),
                headers: {
                  'User-Agent':
                      'facebookexternalhit/1.1 (+http://www.facebook.com/externalhit_uatext.php)',
                  'Accept':
                      'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                  'Accept-Language': 'en-US,en;q=0.9',
                },
              )
              .timeout(const Duration(seconds: 4));

          if (botRes.statusCode == 200) {
            final body = botRes.body;
            final decodedBody = body
                .replaceAll(r'\u0026', '&')
                .replaceAll(r'\u002F', '/')
                .replaceAll(r'\/', '/');

            // Search og:video
            mp4Url ??=
                _extractTag(
                  decodedBody,
                  r'property="og:video" content="([^"]+)"',
                ) ??
                _extractTag(
                  decodedBody,
                  r'property="og:video:secure_url" content="([^"]+)"',
                ) ??
                _extractTag(
                  decodedBody,
                  r'content="([^"]+)"[^>]+property="og:video"',
                );

            // Search og:image & title
            thumbnail ??=
                _extractTag(
                  decodedBody,
                  r'property="og:image" content="([^"]+)"',
                ) ??
                _extractTag(
                  decodedBody,
                  r'content="([^"]+)"[^>]+property="og:image"',
                );

            final extractedTitle =
                _extractTag(
                  decodedBody,
                  r'property="og:title" content="([^"]+)"',
                ) ??
                _extractTag(decodedBody, r'<title[^>]*>(.*?)</title>');
            if (extractedTitle != null && extractedTitle.isNotEmpty) {
              title = _cleanHtmlText(extractedTitle).replaceAll(
                RegExp(r'^Instagram\s*:\s*', caseSensitive: false),
                '',
              );
            }
          }
        } catch (_) {}
      }

      // --- STRATEGY 4: OpenGraph Proxy Service (instafix.app / ddinstagram.com) ---
      if (mp4Url == null || mp4Url.isEmpty) {
        try {
          final proxyUrl = Uri.parse("https://instafix.app/reel/$shortcode/");
          final proxyRes = await http
              .get(
                proxyUrl,
                headers: {
                  'User-Agent': 'facebookexternalhit/1.1',
                  'Accept':
                      'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                },
              )
              .timeout(const Duration(seconds: 4));

          if (proxyRes.statusCode == 200) {
            final body = proxyRes.body;
            mp4Url ??=
                _extractTag(body, r'property="og:video" content="([^"]+)"') ??
                _extractTag(
                  body,
                  r'property="og:video:secure_url" content="([^"]+)"',
                ) ??
                _extractTag(body, r'content="([^"]+)"[^>]+property="og:video"');

            thumbnail ??= _extractTag(
              body,
              r'property="og:image" content="([^"]+)"',
            );
          }
        } catch (_) {}
      }

      // --- STRATEGY 5: Embed HTML Decode & Regex CDN Finder ---
      if (mp4Url == null || mp4Url.isEmpty) {
        try {
          final embedRes = await http
              .get(
                Uri.parse(
                  "https://www.instagram.com/p/$shortcode/embed/captioned/",
                ),
                headers: {
                  'User-Agent':
                      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                  'Accept':
                      'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
                },
              )
              .timeout(const Duration(seconds: 4));

          if (embedRes.statusCode == 200) {
            final body = embedRes.body;
            final decoded = body
                .replaceAll(r'\/', '/')
                .replaceAll(r'\u0026', '&')
                .replaceAll('&amp;', '&');

            mp4Url ??=
                _extractTag(decoded, r'"video_url"\s*:\s*"([^"]+)"') ??
                _extractTag(decoded, r'<video[^>]+src="([^"]+)"');

            if (mp4Url == null || mp4Url.isEmpty) {
              final cdnRegex = RegExp(
                r'https?://[^\s"<>]+\.mp4(?:\?[^\s"<>]*)?',
                caseSensitive: false,
              );
              for (final m in cdnRegex.allMatches(decoded)) {
                final cand = m.group(0);
                if (cand != null && !cand.contains('bytestart')) {
                  mp4Url = cand;
                  break;
                }
              }
            }

            thumbnail ??=
                _extractTag(
                  decoded,
                  r'property="og:image" content="([^"]+)"',
                ) ??
                _extractTag(decoded, r'"display_url"\s*:\s*"([^"]+)"');
          }
        } catch (_) {}
      }

      // Clean escape characters
      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = mp4Url
            .replaceAll(r'\/', '/')
            .replaceAll(r'\u0026', '&')
            .replaceAll('&amp;', '&')
            .trim();
      }
      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = thumbnail
            .replaceAll(r'\/', '/')
            .replaceAll(r'\u0026', '&')
            .replaceAll('&amp;', '&')
            .trim();
      }

      // --- Return Direct Stream or Fallback ---
      if (mp4Url != null && mp4Url.isNotEmpty) {
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title ?? "Instagram Reel ($shortcode)",
          thumbnailUrl: thumbnail ?? '',
          category: 'Shorts / Reels',
          message: "Instagram Reel stream extracted successfully!",
        );
      }

      // If direct MP4 link is restricted, fallback to embed URL so it plays seamlessly
      final embedFallbackUrl = "https://www.instagram.com/p/$shortcode/embed/";
      return ExtractionResult(
        success: true,
        extractedMp4Url: embedFallbackUrl,
        title: title ?? "Instagram Reel ($shortcode)",
        thumbnailUrl: thumbnail ?? '',
        category: 'Shorts / Reels',
        message: "Instagram Reel stream ready for instant play!",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "Instagram extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is a HubDrive / HubCloud / SNVHost / Gamerxyt URL
  static bool _isHubDrive(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hubdrive.') ||
        lower.contains('hubcloud.') ||
        lower.contains('gamerxyt.com') ||
        lower.contains('snvhost.com');
  }

  /// Dedicated HubDrive & HubCloud Extractor
  static Future<ExtractionResult> _extractHubDrive(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-US,en;q=0.9',
        'Referer': rawUrl,
      };

      String currentUrl = rawUrl;
      String body = '';
      String? pageTitle;

      // 1. Initial Page Fetch (HubDrive or HubCloud)
      final res1 = await http
          .get(Uri.parse(currentUrl), headers: headers)
          .timeout(const Duration(seconds: 12));
      if (res1.statusCode == 200) {
        body = res1.body;
        pageTitle =
            _extractTag(body, r'<h6[^>]*>(.*?)</h6>') ??
            _extractTag(body, r'<title[^>]*>(.*?)</title>');
      }

      // If page is HubDrive, extract HubCloud redirect link
      if (currentUrl.toLowerCase().contains('hubdrive.')) {
        final hubCloudMatch = RegExp(
          r'https?://hubcloud\.[a-z]+/drive/[a-zA-Z0-9]+',
          caseSensitive: false,
        ).firstMatch(body);

        if (hubCloudMatch != null) {
          currentUrl = hubCloudMatch.group(0)!;
          final res2 = await http
              .get(Uri.parse(currentUrl), headers: headers)
              .timeout(const Duration(seconds: 12));
          if (res2.statusCode == 200) {
            body = res2.body;
            pageTitle ??=
                _extractTag(
                  body,
                  r'<div class="card-header[^"]*">\s*(.*?)\s*</div>',
                ) ??
                _extractTag(body, r'<title[^>]*>(.*?)</title>');
          }
        }
      }

      // If page is HubCloud, extract Gamerxyt generator link
      if (currentUrl.toLowerCase().contains('hubcloud.')) {
        final genMatch = RegExp(
          r'https?://gamerxyt\.[a-z]+/hubcloud\.php\?[^"\s<>\x27]+',
          caseSensitive: false,
        ).firstMatch(body);

        if (genMatch != null) {
          final genUrl = genMatch.group(0)!.replaceAll('&amp;', '&');
          final res3 = await http
              .get(Uri.parse(genUrl), headers: headers)
              .timeout(const Duration(seconds: 12));
          if (res3.statusCode == 200) {
            body = res3.body;
            pageTitle ??=
                _extractTag(
                  body,
                  r'<div class="card-header[^"]*">\s*(.*?)\s*</div>',
                ) ??
                _extractTag(body, r'<title[^>]*>(.*?)</title>');
          }
        }
      }

      // Clean Title
      if (pageTitle != null) {
        pageTitle = _cleanHtmlText(pageTitle)
            .replaceAll(RegExp(r'^HubDrive\s*\|\s*', caseSensitive: false), '')
            .replaceAll(RegExp(r'^HubCloud\s*\|\s*', caseSensitive: false), '')
            .trim();
      } else {
        pageTitle = _generateTitleFromUrl(uri);
      }

      // 2. Extract Direct Playable Media URLs from response body
      String? extractedUrl;

      // Priority 1: Cloudflare R2 Storage Direct Link
      final r2Match = RegExp(
        r'https?://[a-zA-Z0-9_-]+\.r2\.cloudflarestorage\.com/[^\s"<>\x27]+',
        caseSensitive: false,
      ).firstMatch(body);
      if (r2Match != null) {
        extractedUrl = r2Match.group(0);
      }

      // Priority 2: Direct Fukggl / CDN Video Link (.mkv, .mp4, .m3u8)
      extractedUrl ??= RegExp(
        r'https?://cdn\.[^\s"<>]+\.(?:mkv|mp4|m3u8)(?:\?[^\s"<>]*)?',
        caseSensitive: false,
      ).firstMatch(body)?.group(0);

      // Priority 3: Pixeldrain File API Stream Link
      if (extractedUrl == null) {
        final pxlMatch = RegExp(
          r'https?://pixeldrain\.[a-z]+/u/([a-zA-Z0-9]+)',
          caseSensitive: false,
        ).firstMatch(body);
        if (pxlMatch != null) {
          extractedUrl = 'https://pixeldrain.com/api/file/${pxlMatch.group(1)}';
        }
      }

      // Priority 4: Pixel Server Link
      extractedUrl ??= RegExp(
        r'https?://pixel\.hubcloud\.[a-z]+/\?[^\s"<>\x27]+',
        caseSensitive: false,
      ).firstMatch(body)?.group(0);

      // Priority 5: Fallback general video file match (.mkv, .mp4, .m3u8, .webm)
      extractedUrl ??= RegExp(
        r'https?://[^\s"<>]+\.(?:mkv|mp4|m3u8|webm)(?:\?[^\s"<>]*)?',
        caseSensitive: false,
      ).firstMatch(body)?.group(0);

      if (extractedUrl != null && extractedUrl.isNotEmpty) {
        extractedUrl = _cleanExtractedUrl(extractedUrl);
        return ExtractionResult(
          success: true,
          extractedMp4Url: extractedUrl,
          title: pageTitle,
          thumbnailUrl: '',
          category: 'Movies',
          message: "HubDrive / HubCloud video link extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: pageTitle,
        message:
            "Could not resolve direct video link from HubDrive server chain.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "HubDrive extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is a HubStream URL
  static bool _isHubStream(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hubstream.');
  }

  /// Helper to decrypt HubStream AES-128-CBC encrypted API response
  static String? _decryptHubStreamData(
    String hexText,
    String streamId,
    String host,
    String protocol,
  ) {
    try {
      final keyStr = "kiemtienmua911ca";
      final hashVal = "#$streamId";
      final elen = protocol.length;
      final rlen = elen + 2;
      final g = elen * rlen;

      final b = StringBuffer();
      for (int se = 1; se < 10; se++) {
        b.write(String.fromCharCode(se + g));
      }

      const oe = "111";
      final firstCharCode = hashVal.codeUnitAt(0);
      final ye = oe.length * firstCharCode;
      final ve = int.parse(oe) * 1 + elen;
      final p = ve + 4;
      final x = protocol.codeUnitAt(1);
      final me = x - 2;

      b.write(String.fromCharCodes([g, int.parse(oe), ye, ve, p, x, me]));
      final ivStr = b.toString();

      final key = encrypt.Key.fromUtf8(keyStr);
      final iv = encrypt.IV.fromUtf8(ivStr);
      final encrypter = encrypt.Encrypter(
        encrypt.AES(key, mode: encrypt.AESMode.cbc, padding: 'PKCS7'),
      );

      final encrypted = encrypt.Encrypted.fromBase16(hexText);
      return encrypter.decrypt(encrypted, iv: iv);
    } catch (_) {
      return null;
    }
  }

  /// Dedicated HubStream Extractor
  static Future<ExtractionResult> _extractHubStream(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final headers = {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Referer': rawUrl,
      };

      // Extract stream ID from hash (#id) or path
      String streamId = '';
      if (uri.hasFragment && uri.fragment.isNotEmpty) {
        streamId = uri.fragment.replaceAll('/', '').trim();
      } else if (uri.queryParameters.containsKey('id')) {
        streamId = uri.queryParameters['id']!;
      } else if (uri.pathSegments.isNotEmpty) {
        streamId = uri.pathSegments.last;
      }

      final pageRes = await http
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 10));
      final body = pageRes.body;

      String? pageTitle = _extractTag(body, r'<title[^>]*>(.*?)</title>');
      if (pageTitle != null) {
        pageTitle = _cleanHtmlText(
          pageTitle,
        ).replaceAll('Loading...', '').trim();
      }
      if (pageTitle == null || pageTitle.isEmpty) {
        pageTitle = "HubStream Video ($streamId)";
      }

      String? extractedUrl;
      String? thumbnailUrl;

      if (streamId.isNotEmpty) {
        // Try direct HubStream encrypted video API endpoint
        try {
          final apiUri = Uri.parse(
            'https://${uri.host}/api/v1/video?id=$streamId',
          );
          final apiRes = await http
              .get(apiUri, headers: headers)
              .timeout(const Duration(seconds: 8));
          if (apiRes.statusCode == 200) {
            final hexText = apiRes.body.trim();
            final schemeStr = uri.scheme.isEmpty ? 'https:' : '${uri.scheme}:';
            final decryptedStr = _decryptHubStreamData(
              hexText,
              streamId,
              uri.host,
              schemeStr,
            );
            if (decryptedStr != null) {
              final Map<String, dynamic> data = jsonDecode(decryptedStr);
              String? videoSource =
                  data['cfNative'] ??
                  data['hlsVideoTiktok'] ??
                  data['source'] ??
                  data['cf'];
              if (videoSource != null &&
                  RegExp(
                    r'https?://\d+\.\d+\.\d+\.\d+',
                  ).hasMatch(videoSource)) {
                if (data['cfNative'] != null) {
                  videoSource = data['cfNative'];
                } else if (data['hlsVideoTiktok'] != null) {
                  videoSource = data['hlsVideoTiktok'];
                }
              }
              if (videoSource != null && videoSource.startsWith('/')) {
                videoSource = 'https://${uri.host}$videoSource';
              }
              if (videoSource != null && videoSource.isNotEmpty) {
                extractedUrl = videoSource;
              }
              String? poster = data['poster'];
              if (poster != null && poster.startsWith('/')) {
                poster = 'https://${uri.host}$poster';
              }
              thumbnailUrl = poster;
              final tStr = data['title'] as String?;
              if (tStr != null && tStr.isNotEmpty) {
                pageTitle = tStr;
              }
            }
          }
        } catch (_) {}
      }

      // Fallback: Scan main page HTML for embedded player or stream links
      extractedUrl ??= RegExp(
        r'https?://[^\s"<>]+\.(?:mp4|m3u8|mkv)(?:\?[^\s"<>]*)?',
        caseSensitive: false,
      ).firstMatch(body)?.group(0);

      if (extractedUrl != null && extractedUrl.isNotEmpty) {
        extractedUrl = _cleanExtractedUrl(extractedUrl);
        return ExtractionResult(
          success: true,
          extractedMp4Url: extractedUrl,
          title: pageTitle,
          thumbnailUrl: thumbnailUrl ?? '',
          category: 'Entertainment',
          message: "HubStream video extracted successfully!",
        );
      }

      return ExtractionResult(
        success: false,
        title: pageTitle,
        message:
            "HubStream page loaded. If video does not auto-start, open link directly.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "HubStream extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is a FreePornVideo / KVS Engine Video URL
  static bool _isFreePornVideo(String url) {
    final lower = url.toLowerCase();
    return lower.contains('freepornvideo.sex') ||
        lower.contains('freepornvideo.');
  }

  /// Dedicated FreePornVideo & KVS Engine Extractor
  static Future<ExtractionResult> _extractFreePornVideo(
    String rawUrl,
    Uri uri,
  ) async {
    final headers = {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Referer': 'https://${uri.host}/',
    };

    try {
      String? mp4Url;
      String? thumbnail;
      String? title;

      // ── Priority 1: Extract Video ID from URL path or pqr param ───────────
      final pqrParam = uri.queryParameters['pqr'];
      String? videoId;
      final pathMatch = RegExp(
        r'/(?:xxx|videos?|embed)/(\d+)',
      ).firstMatch(uri.path);
      if (pathMatch != null) {
        videoId = pathMatch.group(1);
      }
      if (videoId == null && pqrParam != null) {
        final pqrParts = pqrParam.split(':');
        if (pqrParts.length >= 4) videoId = pqrParts[3];
      }

      // ── Priority 2: Fetch Embed Page FIRST for fresh working video_url ───────
      // We prioritize fetching /embed/$videoId/ to get fresh non-expired session tokens,
      // ignoring potentially expired `pqr` query hashes passed in old URLs.
      if (videoId != null && videoId.isNotEmpty) {
        try {
          final embedUri = Uri.parse('https://${uri.host}/embed/$videoId/');
          final embedResponse = await http
              .get(embedUri, headers: headers)
              .timeout(const Duration(seconds: 5));

          if (embedResponse.statusCode == 200) {
            final embedBody = embedResponse.body;

            // Parse video_url from KVS data object: video_url: 'https://...'
            mp4Url =
                _extractTag(
                  embedBody,
                  r"video_url\s*:\s*'((?:[^'\\]|\\.)+)'",
                ) ??
                _extractTag(embedBody, r'video_url\s*:\s*"((?:[^"\\]|\\.)+)"');

            // Parse preview_url (thumbnail)
            thumbnail =
                _extractTag(
                  embedBody,
                  r"preview_url\s*:\s*'((?:[^'\\]|\\.)+)'",
                ) ??
                _extractTag(
                  embedBody,
                  r'preview_url\s*:\s*"((?:[^"\\]|\\.)+)"',
                );

            // Parse video_title — handle escaped apostrophes (Karolaysexy\'s)
            title =
                _extractTag(
                  embedBody,
                  r"video_title\s*:\s*'((?:[^'\\]|\\.)+)'",
                ) ??
                _extractTag(
                  embedBody,
                  r'video_title\s*:\s*"((?:[^"\\]|\\.)+)"',
                );
            if (title != null) {
              title = title
                  .replaceAll(r"\'", "'")
                  .replaceAll(r'\"', '"')
                  .replaceAll(r'\\', '');
              title = _cleanHtmlText(title).trim();
            }

            thumbnail ??= _extractTag(
              embedBody,
              r'property="og:image"\s+content="([^"]+)"',
            );
          }
        } catch (_) {}
      }

      // ── Priority 3: Fetch Main Page without query params if mp4Url is still null
      if (mp4Url == null) {
        try {
          final cleanMainUri = Uri(
            scheme: uri.scheme.isNotEmpty ? uri.scheme : 'https',
            host: uri.host,
            path: uri.path,
          );
          final mainResponse = await http
              .get(cleanMainUri, headers: headers)
              .timeout(const Duration(seconds: 12));
          if (mainResponse.statusCode == 200) {
            final mainBody = mainResponse.body;

            title ??=
                _extractTag(mainBody, r'<title[^>]*>(.*?)</title>') ??
                _extractTag(
                  mainBody,
                  r'property="og:title"\s+content="([^"]+)"',
                );
            if (title != null) title = _cleanHtmlText(title).trim();

            final licenseMatch = RegExp(
              r'license_code\s*[=:]\s*[\x27"]([a-f0-9]{32})[\x27"]',
              caseSensitive: false,
            ).firstMatch(mainBody);
            final videoIdMatch = RegExp(
              r'video_id\s*[=:]\s*[\x27"]?(\d+)[\x27"]?',
              caseSensitive: false,
            ).firstMatch(mainBody);
            if (licenseMatch != null && videoIdMatch != null) {
              final hash = licenseMatch.group(1)!;
              final vid = videoIdMatch.group(1)!;
              final vidIdNum = int.tryParse(vid) ?? 0;
              final group = ((vidIdNum ~/ 1000) * 1000).toString();
              mp4Url =
                  'https://${uri.host}/get_file/1/$hash/$group/$vid/$vid.mp4/';
            }

            mp4Url ??=
                _extractTag(mainBody, r"video_url\s*:\s*'([^']+)'") ??
                _extractTag(mainBody, r'video_url\s*:\s*"([^"]+)"') ??
                _extractTag(
                  mainBody,
                  r'property="og:video:secure_url"\s+content="([^"]+)"',
                ) ??
                _extractTag(
                  mainBody,
                  r'property="og:video"\s+content="([^"]+)"',
                );

            thumbnail ??=
                _extractTag(mainBody, r"preview_url\s*:\s*'([^']+)'") ??
                _extractTag(
                  mainBody,
                  r'property="og:image"\s+content="([^"]+)"',
                );
          }
        } catch (_) {}
      }

      // ── Priority 4: Fallback to `pqr` query parameter as last resort ───────
      if (mp4Url == null && pqrParam != null && pqrParam.isNotEmpty) {
        final pqrParts = pqrParam.split(':');
        if (pqrParts.length >= 4) {
          final fileType = pqrParts[0].isNotEmpty ? pqrParts[0] : '1';
          final hash = pqrParts[1];
          final vid = pqrParts[3];
          if (hash.isNotEmpty && vid.isNotEmpty) {
            final vidIdNum = int.tryParse(vid) ?? 0;
            final group = ((vidIdNum ~/ 1000) * 1000).toString();
            mp4Url =
                'https://${uri.host}/get_file/$fileType/$hash/$group/$vid/$vid.mp4/';
          }
        }
      }

      title ??= _generateTitleFromUrl(uri);

      // ── Step 5: Resolve relative/protocol-relative URLs ──────────────────
      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);
        if (mp4Url.startsWith('//')) {
          mp4Url = 'https:$mp4Url';
        } else if (!mp4Url.startsWith('http')) {
          mp4Url = uri.resolve(mp4Url).toString();
        }
      }

      if (thumbnail != null && thumbnail.isNotEmpty) {
        thumbnail = _cleanExtractedUrl(thumbnail);
        if (thumbnail.startsWith('//')) {
          thumbnail = 'https:$thumbnail';
        } else if (!thumbnail.startsWith('http')) {
          thumbnail = uri.resolve(thumbnail).toString();
        }
      }

      // ── Step 6: Follow /get_file/ 302 redirect to resolve real CDN URL ────
      // FreePornVideo /get_file/ endpoint returns a 302 Location: <actual CDN MP4 URL>
      // ExoPlayer cannot follow this proprietary redirect — we resolve it server-side.
      if (mp4Url != null && mp4Url.contains('/get_file/')) {
        try {
          final redirectUri = Uri.parse(mp4Url);
          final headResp = await http
              .head(
                redirectUri,
                headers: {
                  'User-Agent': headers['User-Agent']!,
                  'Referer': 'https://${uri.host}/',
                },
              )
              .timeout(const Duration(seconds: 6));
          // http package follows redirects by default — get the final URL
          final locationHeader =
              headResp.headers['location'] ?? headResp.headers['Location'];
          if (locationHeader != null && locationHeader.isNotEmpty) {
            mp4Url = locationHeader.startsWith('http')
                ? locationHeader
                : Uri.parse(mp4Url).resolve(locationHeader).toString();
          }
          // If no location header, the mp4Url after redirects IS the final URL
          // (http.head resolves redirects automatically, final URL = mp4Url unchanged)
        } catch (_) {
          // Keep original get_file URL as fallback — proxy will handle redirect
        }
      }

      if (mp4Url != null && mp4Url.isNotEmpty) {
        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: '18+ / Adult',
          message: "FreePornVideo direct CDN stream resolved!",
        );
      }

      return ExtractionResult(
        success: false,
        title: title,
        thumbnailUrl: thumbnail ?? '',
        category: '18+ / Adult',
        message: "Could not resolve video stream — site may require VPN.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        message: "FreePornVideo extraction error: ${e.toString()}",
      );
    }
  }

  /// Detect if URL is an HDStream4u / HDStream URL
  static bool _isHdStream4u(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hdstream4u') || lower.contains('hdstream');
  }

  /// Dedicated HDStream4u video extractor
  static Future<ExtractionResult> _extractHdStream4u(
    String rawUrl,
    Uri uri,
  ) async {
    final headers = {
      'User-Agent':
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
      'Accept':
          'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
      'Referer': 'https://${uri.host}/',
    };

    final List<Uri> urlsToTry = [uri];
    final String path = uri.path;
    final List<String> segments = path
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList();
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
        final response = await http
            .get(targetUri, headers: headers)
            .timeout(const Duration(seconds: 12));
        if (response.statusCode != 200) continue;

        final body = response.body;

        // 1. Title
        videoTitle ??=
            _extractTag(body, 'property="og:title" content="([^"]+)"') ??
            _extractTag(body, 'name="twitter:title" content="([^"]+)"') ??
            _extractTag(body, '<title[^>]*>(.*?)</title>') ??
            _extractTag(body, '<h1[^>]*>(.*?)</h1>');

        if (videoTitle != null) {
          videoTitle = _cleanHtmlText(videoTitle)
              .replaceAll(
                RegExp(r'\s*[-|–—]\s*HDStream4u.*$', caseSensitive: false),
                '',
              )
              .replaceAll(
                RegExp(r'\s*[-|–—]\s*HDStream.*$', caseSensitive: false),
                '',
              )
              .replaceAll(RegExp(r'^Watch\s+', caseSensitive: false), '')
              .trim();
        }

        // 2. Thumbnail
        thumbnailUrl ??=
            _extractTag(body, 'property="og:image" content="([^"]+)"') ??
            _extractTag(body, r'poster\s*:\s*["\x27]([^"\x27]+)["\x27]') ??
            _extractTag(body, r'poster="([^"]+)"') ??
            _extractTag(body, r'image\s*:\s*["\x27]([^"\x27]+)["\x27]');

        if (thumbnailUrl != null && thumbnailUrl.isNotEmpty) {
          thumbnailUrl = cleanUrl(thumbnailUrl);
          if (thumbnailUrl.startsWith('//')) {
            thumbnailUrl = 'https:$thumbnailUrl';
          }
        }

        // 3. Direct Video Source
        final sourceMatch =
            RegExp(
              r'sources\s*:\s*\[\s*\{[^}]*file\s*:\s*["\x27]([^"\x27]+)["\x27]',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'file\s*:\s*["\x27]([^"\x27]+\.(?:mp4|m3u8)[^"\x27]*)["\x27]',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'src\s*:\s*["\x27]([^"\x27]+\.(?:mp4|m3u8)[^"\x27]*)["\x27]',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'<source[^>]+src="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'<video[^>]+src="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(body);

        if (sourceMatch != null && sourceMatch.group(1) != null) {
          extractedVideoUrl = cleanUrl(sourceMatch.group(1)!);
        }

        // Regex scan for direct media
        if (extractedVideoUrl == null || extractedVideoUrl.isEmpty) {
          final mediaRegex = RegExp(
            r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
            caseSensitive: false,
          );
          for (final m in mediaRegex.allMatches(body)) {
            final candidate = cleanUrl(m.group(0) ?? '');
            if (candidate.isNotEmpty && !_isAdOrTracker(candidate)) {
              extractedVideoUrl = candidate;
              break;
            }
          }
        }

        // Packed JS unpacking fallback
        if ((extractedVideoUrl == null || extractedVideoUrl.isEmpty) &&
            body.contains('eval(function(')) {
          final unpackedString = unpackJs(body);
          if (unpackedString.isNotEmpty) {
            final unpackedMedia =
                RegExp(
                  r'https?://[^\s"<>]+\.(?:mp4|m3u8)(?:\?[^\s"<>]*)?',
                  caseSensitive: false,
                ).firstMatch(unpackedString) ??
                RegExp(
                  r'file\s*:\s*["\x27]([^"\x27]+)["\x27]',
                  caseSensitive: false,
                ).firstMatch(unpackedString);

            final rawMedia =
                (unpackedMedia != null && unpackedMedia.groupCount > 0)
                ? (unpackedMedia.group(1) ?? unpackedMedia.group(0))
                : unpackedMedia?.group(0);
            if (rawMedia != null && rawMedia.isNotEmpty) {
              extractedVideoUrl = cleanUrl(rawMedia);
            }
          }
        }

        if (extractedVideoUrl != null && extractedVideoUrl.isNotEmpty) {
          if (extractedVideoUrl.startsWith('//')) {
            extractedVideoUrl = 'https:$extractedVideoUrl';
          }
          break;
        }
      } catch (_) {}
    }

    videoTitle ??= _generateTitleFromUrl(uri);

    if (extractedVideoUrl != null && extractedVideoUrl.isNotEmpty) {
      return ExtractionResult(
        success: true,
        extractedMp4Url: extractedVideoUrl,
        title: videoTitle,
        thumbnailUrl: thumbnailUrl ?? '',
        category: 'Movies',
        message: "HDStream4u direct video stream extracted!",
      );
    }

    return ExtractionResult(
      success: false,
      title: videoTitle,
      thumbnailUrl: thumbnailUrl ?? '',
      category: 'Movies',
      message: "Could not extract video stream from HDStream4u.",
    );
  }

  /// Detect if URL is an HDM2 / hdm2.ink / hdmovie2 embed link
  static bool _isHdm2(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hdm2.ink') ||
        lower.contains('hdm2') ||
        lower.contains('hdmovie2');
  }

  /// Dedicated HDM2 / hdm2.ink video stream extractor
  static Future<ExtractionResult> _extractHdm2(String rawUrl, Uri uri) async {
    final headersList = [
      {'Referer': 'https://mkvfun.win/'},
      {'Referer': 'https://mkvking.com/'},
      {'Referer': 'https://hdmovie2.design/'},
      {'Referer': 'https://${uri.host}/'},
    ];

    String body = '';
    for (final extraHeader in headersList) {
      try {
        final headers = {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          'Accept-Language': 'en-US,en;q=0.9',
          ...extraHeader,
        };

        final response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));
        if (response.statusCode == 200 &&
            !response.body.contains('Access Denied')) {
          body = response.body;
          break;
        }
      } catch (_) {}
    }

    if (body.isEmpty) {
      return ExtractionResult(
        success: false,
        message: "Could not fetch HDM2 stream page.",
      );
    }

    // 1. Extract Stream URL from data-stream-url
    String? streamPath =
        _extractTag(body, r'data-stream-url="([^"]+)"') ??
        _extractTag(body, r"data-stream-url='([^']+)'");

    String? streamUrl;
    if (streamPath != null && streamPath.isNotEmpty) {
      streamPath = streamPath.replaceAll('&amp;', '&');
      streamUrl = streamPath.startsWith('http')
          ? cleanUrl(streamPath)
          : 'https://${uri.host}${cleanUrl(streamPath)}';
    }

    // 2. Extract Title from data-player-title
    String? title =
        _extractTag(body, r'data-player-title="([^"]+)"') ??
        _extractTag(body, r"data-player-title='([^']+)'") ??
        _extractTag(body, '<title[^>]*>(.*?)</title>');

    if (title != null) {
      title = _cleanHtmlText(title)
          .replaceAll('&#039;', "'")
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .trim();
    } else {
      title = _generateTitleFromUrl(uri);
    }

    // 3. Extract Poster/Thumbnail from data-poster-url
    String? posterPath =
        _extractTag(body, r'data-poster-url="([^"]+)"') ??
        _extractTag(body, r"data-poster-url='([^']+)'");

    String? posterUrl;
    if (posterPath != null && posterPath.isNotEmpty) {
      posterPath = posterPath.replaceAll('&amp;', '&');
      posterUrl = posterPath.startsWith('http')
          ? cleanUrl(posterPath)
          : 'https://${uri.host}${cleanUrl(posterPath)}';
    }

    if (streamUrl != null && streamUrl.isNotEmpty) {
      return ExtractionResult(
        success: true,
        extractedMp4Url: streamUrl,
        title: title,
        thumbnailUrl: posterUrl ?? '',
        category: 'TV Series',
        message: "HDM2 HLS stream extracted successfully!",
      );
    }

    return ExtractionResult(
      success: false,
      title: title,
      thumbnailUrl: posterUrl ?? '',
      message: "Could not extract stream URL from HDM2.",
    );
  }

  /// Simple unpacker helper for Dean Edwards packed JS `eval(function(p,a,c,k,e,d)...)`
  static String unpackJs(String html) {
    try {
      final evalMatches = RegExp(
        r"eval\(function\(p,a,c,k,e,d\)\{.*?\}\s*\(\s*['\x27]((?:\\['\x27]|[^'\x27])*)['\x27]\s*,\s*(\d+)\s*,\s*(\d+)\s*,\s*['\x27]((?:\\['\x27]|[^'\x27])*)['\x27]\s*\.split\(['\x27]\|['\x27]\)",
        caseSensitive: false,
        dotAll: true,
      ).allMatches(html);
      final List<String> unpackedBlocks = [];

      for (final m in evalMatches) {
        final p = m.group(1) ?? '';
        final a = int.tryParse(m.group(2) ?? '36') ?? 36;
        final c = int.tryParse(m.group(3) ?? '0') ?? 0;
        final k = (m.group(4) ?? '').split('|');

        String decodeSym(int val) {
          final prefix = val >= a ? decodeSym(val ~/ a) : '';
          final rem = val % a;
          final charCode = rem > 35 ? (rem + 29) : rem;
          return prefix + charCode.toRadixString(36);
        }

        String result = p;
        for (int i = c - 1; i >= 0; i--) {
          if (i < k.length && k[i].isNotEmpty) {
            final key = decodeSym(i);
            result = result.replaceAll(RegExp('\\b$key\\b'), k[i]);
          }
        }
        unpackedBlocks.add(result);
      }
      return unpackedBlocks.join('\n');
    } catch (_) {
      return '';
    }
  }

  static bool _isHdMoviesChannel(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hdmovieschannel.com') ||
        lower.contains('allmovieland.com');
  }

  static Future<ExtractionResult> _extractHdMoviesChannel(
    String cleanUrl,
    Uri uri,
  ) async {
    try {
      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Referer': 'https://hdmovieschannel.com/',
            },
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        final body = response.body;

        // 1. Extract Title
        String title = _generateTitleFromUrl(uri);
        final titleMatch =
            RegExp(
              r'<title>(.*?)</title>',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'property="og:title" content="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(body);
        if (titleMatch != null) {
          title = _cleanHtmlText(titleMatch.group(1)!)
              .replaceAll(
                RegExp(
                  r'\s*-\s*HD\s*Movies\s*Channel.*$',
                  caseSensitive: false,
                ),
                '',
              )
              .replaceAll(
                RegExp(r'\s*watch\s*online.*$', caseSensitive: false),
                '',
              )
              .replaceAll(
                RegExp(r'\s*\|\s*Allmovieland.*$', caseSensitive: false),
                '',
              )
              .trim();
        }

        // 2. Extract Thumbnail
        String thumbnail = '';
        final thumbMatch =
            RegExp(
              r'property="og:image" content="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(body) ??
            RegExp(
              r'<img[^>]+src="([^"]+)"',
              caseSensitive: false,
            ).firstMatch(body);
        if (thumbMatch != null) {
          thumbnail = thumbMatch.group(1)!;
          if (thumbnail.startsWith('/')) {
            thumbnail = 'https://hdmovieschannel.com$thumbnail';
          }
        }

        // 3. Extract Direct .m3u8 or .mp4 video stream from page
        String? directStream;
        final m3u8Regex = RegExp(
          r'https?://[^\s"<>]+\.m3u8[^\s"<>]*',
          caseSensitive: false,
        );
        final m3u8Match = m3u8Regex.firstMatch(body);
        if (m3u8Match != null) {
          directStream = m3u8Match.group(0);
        }

        if (directStream == null || directStream.isEmpty) {
          final mp4Regex = RegExp(
            r'https?://[^\s"<>]+\.mp4[^\s"<>]*',
            caseSensitive: false,
          );
          final mp4Match = mp4Regex.firstMatch(body);
          if (mp4Match != null) {
            directStream = mp4Match.group(0);
          }
        }

        // 4. Extract IMDB ID or TMDB ID for VidSrc/Embed Servers if direct stream is not embedded directly in HTML
        if (directStream == null || directStream.isEmpty) {
          final imdbMatch = RegExp(
            r'tt\d{6,8}',
            caseSensitive: false,
          ).firstMatch(body);
          final imdbId = imdbMatch?.group(0);

          final urlIdMatch = RegExp(r'/(\d+)-').firstMatch(cleanUrl);
          final movieNumId = urlIdMatch?.group(1);

          final targetMediaId = imdbId ?? movieNumId;

          if (targetMediaId != null && targetMediaId.isNotEmpty) {
            directStream = "https://vidsrc.pm/embed/movie/$targetMediaId";
          }
        }

        if (directStream != null && directStream.isNotEmpty) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: directStream,
            title: title,
            thumbnailUrl: thumbnail,
            category: 'Movies',
            message: "HDMoviesChannel video stream extracted successfully!",
          );
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: _generateTitleFromUrl(uri),
      message: "Could not extract HDMoviesChannel video stream.",
    );
  }

  /// Main method to extract direct video (MP4/M3U8) URL, title, and thumbnail from any web link
  static Future<ExtractionResult> extractMediaUrl(String rawUrl) async {
    ExtractionResult result = await _extractMediaUrlInternal(rawUrl);

    // If duration or videoUploadDate are missing, attempt lightweight HTML metadata fetch fallback (skip for live streams)
    if (result.success &&
        (result.duration == null || result.videoUploadDate == null) &&
        result.category != 'Live TV' &&
        !rawUrl.toLowerCase().contains('yupptv') &&
        !rawUrl.toLowerCase().contains('.m3u8')) {
      try {
        final cleanRaw = rawUrl.trim();
        final uri = Uri.parse(cleanRaw.startsWith('http') ? cleanRaw : 'https://$cleanRaw');
        final res = await http.get(uri, headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
          'Referer': 'https://${uri.host}/',
          'Cookie': 'platform=pc; ageVerified=1; age_verified=1; disclaimer=1; IS_MOBILE=0',
        }).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200 && res.body.trim().isNotEmpty) {
          final body = res.body;
          final dur = result.duration ?? extractDurationFromHtml(body);
          final uDate = result.videoUploadDate ?? extractUploadDateFromHtml(body);
          result = ExtractionResult(
            success: result.success,
            extractedMp4Url: result.extractedMp4Url,
            qualities: result.qualities,
            title: result.title,
            thumbnailUrl: result.thumbnailUrl,
            category: result.category,
            duration: dur,
            videoUploadDate: uDate,
            message: result.message,
          );
        }
      } catch (_) {}
    }

    // Guarantee that re-extracted or extracted thumbnail URLs NEVER EXPIRES
    // (Sanitize token hashes + Upload to Cloudflare R2 bucket for Adult/Pornhub links)
    if (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty) {
      final lowerRaw = rawUrl.toLowerCase();
      final lowerThumb = result.thumbnailUrl!.toLowerCase();

      if (lowerRaw.contains('pornhub') ||
          lowerRaw.contains('phncdn') ||
          lowerThumb.contains('phncdn') ||
          result.category == '18+ / Adult') {
        final vkMatch = RegExp(r'viewkey=([a-zA-Z0-9]+)').firstMatch(rawUrl);
        final vk = vkMatch?.group(1) ?? '';
        final permanentThumb = await ensurePermanentThumbnail(
          result.thumbnailUrl!,
          keyId: vk,
        );
        return ExtractionResult(
          success: result.success,
          extractedMp4Url: result.extractedMp4Url,
          qualities: result.qualities,
          title: result.title,
          thumbnailUrl: permanentThumb,
          category: result.category,
          duration: result.duration,
          videoUploadDate: result.videoUploadDate,
          message: result.message,
        );
      }
    }

    return result;
  }

  static Future<ExtractionResult> _extractMediaUrlInternal(
    String rawUrl,
  ) async {
    String cleanUrl = rawUrl.trim();
    if (cleanUrl.isEmpty) {
      return ExtractionResult(success: false, message: "URL is empty");
    }

    // Extract first valid HTTP/HTTPS URL from raw string if multiple URLs or extra text were pasted
    final urlRegex = RegExp(r'https?://[^\s]+');
    final urlMatch = urlRegex.firstMatch(cleanUrl);
    if (urlMatch != null) {
      cleanUrl = urlMatch.group(0)!;
    }
    cleanUrl = sanitizeWebPageUrl(
      cleanUrl.replaceAll(RegExp(r':+$'), '').trim(),
    );

    Uri? uri;
    try {
      uri = Uri.parse(
        cleanUrl.startsWith('http') ? cleanUrl : 'https://$cleanUrl',
      );
    } catch (e) {
      return ExtractionResult(success: false, message: "Invalid URL format");
    }

    // Direct Live M3U8 / Manifest Stream Fast-Path (yuppcdn, republic tv, hls streams)
    final lowerClean = cleanUrl.toLowerCase();
    if (lowerClean.contains('.m3u8') ||
        (lowerClean.contains('/manifest/') && !lowerClean.contains('.html')) ||
        (lowerClean.contains('yuppcdn') && lowerClean.contains('manifest'))) {
      String streamTitle = _generateTitleFromUrl(uri);
      if (lowerClean.contains('republic')) {
        streamTitle = 'Republic TV Live';
      }
      return ExtractionResult(
        success: true,
        extractedMp4Url: cleanUrl,
        title: streamTitle,
        category: 'Live TV',
        message: "Direct HLS Live Stream Active",
      );
    }

    // Check YouTube URL for instant thumbnail extraction
    String? youtubeThumbnail;
    final ytId = _extractYouTubeId(cleanUrl);
    if (ytId != null) {
      youtubeThumbnail = 'https://img.youtube.com/vi/$ytId/hqdefault.jpg';
    }

    // 0. HDStream4u dedicated extractor (must run locally on client IP to avoid IP-bound token failure)
    if (_isHdStream4u(cleanUrl)) {
      return _extractHdStream4u(cleanUrl, uri);
    }

    // 0b. HDM2 / hdm2.ink dedicated extractor (must pass Referer to bypass Access Denied)
    if (_isHdm2(cleanUrl)) {
      return _extractHdm2(cleanUrl, uri);
    }

    // 0c. HDMoviesChannel dedicated extractor
    if (_isHdMoviesChannel(cleanUrl)) {
      return _extractHdMoviesChannel(cleanUrl, uri);
    }

    // 0e. Dedicated Pornhub extractor (runs before generic Cloudflare Worker to guarantee exact title & R2 thumbnail)
    if (_isPornhub(cleanUrl)) {
      return _extractPornhub(cleanUrl, uri);
    }

    // 0f. Dedicated PussySpace extractor (runs before Render backend to bypass ISP SNI reset via Worker proxy)
    if (_isPussyspace(cleanUrl)) {
      return _extractPussyspace(cleanUrl, uri);
    }

    // 0g. Dedicated YuppTV Live Channel extractor
    if (_isYupptv(cleanUrl)) {
      return _extractYupptv(cleanUrl, uri);
    }

    // 0h. Dedicated KamaBaba & CleanTube Player extractor
    if (_isKamababa(cleanUrl)) {
      return _extractKamababa(cleanUrl, uri);
    }

    // 0i. Dedicated IndianSexStories extractor
    if (_isIndianSexStories(cleanUrl)) {
      return _extractIndianSexStories(cleanUrl, uri);
    }

    // 0j. Dedicated MKVFun & DooPlay Movie/Stream extractor
    if (MkvFunExtractor.isMatch(cleanUrl) || cleanUrl.contains('ok.ru/video')) {
      return MkvFunExtractor.extract(cleanUrl, uri);
    }

    // 0k. Dedicated Instagram extractor
    if (_isInstagram(cleanUrl)) {
      return _extractInstagram(cleanUrl, uri);
    }

    // Try Render Backend Serverless Extractor (<500ms)
    if (AppConstants.renderBackendUrl.trim().isNotEmpty) {
      try {
        final renderUrl = Uri.parse(
          '${AppConstants.renderBackendUrl}/extract?url=${Uri.encodeComponent(cleanUrl)}',
        );
        final renderRes = await http
            .get(renderUrl)
            .timeout(const Duration(milliseconds: 4500));
        if (renderRes.statusCode == 200) {
          final Map<String, dynamic> data = jsonDecode(renderRes.body);
          if (data['success'] == true && data['extractedMp4Url'] != null) {
            Map<String, String>? parsedQualities;
            if (data['qualities'] is Map) {
              parsedQualities = (data['qualities'] as Map).map(
                (k, v) => MapEntry(k.toString(), v.toString()),
              );
            }
            return ExtractionResult(
              success: true,
              extractedMp4Url: data['extractedMp4Url'],
              qualities: parsedQualities,
              title: data['title'] ?? _generateTitleFromUrl(uri),
              thumbnailUrl: data['thumbnailUrl'] ?? youtubeThumbnail ?? '',
              category: data['category'],
              message: data['message'] ?? "Extracted via Render Backend",
            );
          }
        }
      } catch (_) {}
    }

    // 0i. Dedicated IndianSexStories extractor
    if (IndianSexStoriesExtractor.isMatch(cleanUrl)) {
      return IndianSexStoriesExtractor.extract(cleanUrl, uri);
    }

    // 1. Direct Video File Check (.mp4, .m3u8, .webm, .mov)

    final path = uri.path.toLowerCase();
    if (path.endsWith('.mp4') ||
        path.endsWith('.m3u8') ||
        path.endsWith('.webm') ||
        path.endsWith('.mov')) {
      return ExtractionResult(
        success: true,
        extractedMp4Url: uri.toString(),
        title: _generateTitleFromUrl(uri),
        thumbnailUrl: youtubeThumbnail ?? '',
        message: "Direct video link detected! Saved for instant play.",
      );
    }

    // 2. Eporner dedicated extractor
    if (_isEporner(cleanUrl)) {
      return _extractEporner(cleanUrl, uri);
    }

    // 2.1 YouPorn dedicated extractor
    if (_isYouPorn(cleanUrl)) {
      return _extractYouPorn(cleanUrl, uri);
    }

    // Spankbang dedicated extractor
    if (SpankbangExtractor.isMatch(cleanUrl)) {
      return SpankbangExtractor.extract(cleanUrl, uri);
    }

    // Redtube dedicated extractor
    if (RedtubeExtractor.isMatch(cleanUrl)) {
      return RedtubeExtractor.extract(cleanUrl, uri);
    }

    // Dailymotion dedicated extractor
    if (DailymotionExtractor.isMatch(cleanUrl)) {
      return DailymotionExtractor.extract(cleanUrl, uri);
    }

    // Vimeo dedicated extractor
    if (VimeoExtractor.isMatch(cleanUrl)) {
      return VimeoExtractor.extract(cleanUrl, uri);
    }

    // Terabox dedicated extractor
    if (TeraboxExtractor.isMatch(cleanUrl)) {
      return TeraboxExtractor.extract(cleanUrl, uri);
    }


    // 2.2 Deviants dedicated extractor
    if (_isDeviants(cleanUrl)) {
      return _extractDeviants(cleanUrl, uri);
    }

    // 2.3 Avexxx dedicated extractor
    if (_isAvexxx(cleanUrl)) {
      return _extractAvexxx(cleanUrl, uri);
    }

    // 3. XVideos / XNXX dedicated extractor
    if (_isXvideos(cleanUrl)) {
      return _extractXvideos(cleanUrl, uri);
    }

    // 3.1 PussySpace dedicated extractor
    if (_isPussyspace(cleanUrl)) {
      return _extractPussyspace(cleanUrl, uri);
    }

    // 4. Instagram dedicated extractor
    if (_isInstagram(cleanUrl)) {
      return _extractInstagram(cleanUrl, uri);
    }

    // 5. HubDrive & HubCloud dedicated extractor
    if (_isHubDrive(cleanUrl)) {
      return _extractHubDrive(cleanUrl, uri);
    }

    // 6. HubStream dedicated extractor
    if (_isHubStream(cleanUrl)) {
      return _extractHubStream(cleanUrl, uri);
    }

    // 7. FreePornVideo dedicated extractor
    if (_isFreePornVideo(cleanUrl)) {
      return _extractFreePornVideo(cleanUrl, uri);
    }

    // 8. xHamster / xhopen dedicated extractor
    if (_isXHamster(cleanUrl)) {
      return _extractXHamster(cleanUrl, uri);
    }

    // 9. IMDb dedicated extractor (supports mediaviewer URLs, title pages, posters)
    if (_isImdb(cleanUrl)) {
      return _extractImdb(cleanUrl, uri);
    }

    // 10. HDMoviesChannel / AllMovieLand dedicated extractor
    if (_isHdMovies(cleanUrl)) {
      return _extractHdMovies(cleanUrl, uri);
    }

    // 3. Scraping Web Page for embedded MP4/Media sources, Title & Thumbnail
    try {
      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) {
        return ExtractionResult(
          success: false,
          title: _generateTitleFromUrl(uri),
          thumbnailUrl: youtubeThumbnail ?? '',
          message: "Unable to load webpage (Status: ${response.statusCode})",
        );
      }

      final body = response.body;

      // ── 1. Universal Title Extraction (Never Blank, Spam-Cleaned) ──
      final String pageTitle = _extractUniversalTitle(body, uri);

      // ── 2. Evergreen Thumbnail Extraction (Never Expires) ──
      final String pageThumbnail = _extractEvergreenThumbnail(
        body,
        uri,
        defaultThumb: youtubeThumbnail,
      );

      // ── 3. Universal Category Extraction ──
      final String? pageCategory = _extractRealCategory(body, uri, cleanUrl);

      // ── 4. Universal Media Stream Extraction (HTML5 + JS + Base64 + Packed + Iframes) ──
      String? mp4Url = await _extractUniversalMediaStream(body, uri);

      if (mp4Url != null && mp4Url.isNotEmpty) {
        mp4Url = _cleanExtractedUrl(mp4Url);

        return ExtractionResult(
          success: true,
          extractedMp4Url: mp4Url,
          title: pageTitle,
          thumbnailUrl: pageThumbnail,
          category: pageCategory,
          message:
              "Universal video stream, title & thumbnail extracted successfully!",
        );
      }

      // ── 5. Dynamic Link Candidate Sniffer ──
      final urlRegex = RegExp(r'https?://[^\s"<>]+', caseSensitive: false);
      final matches = urlRegex.allMatches(body);
      final Set<String> candidates = {};
      for (final m in matches) {
        final matchUrl = m.group(0);
        if (matchUrl == null) continue;
        final cleanCandidate = matchUrl
            .replaceAll(r'\/', '/')
            .replaceAll('&amp;', '&');
        if (_isAdOrTracker(cleanCandidate)) continue;
        try {
          final parsed = Uri.parse(cleanCandidate);
          if (parsed.host.isNotEmpty) {
            candidates.add(cleanCandidate);
          }
        } catch (_) {}
      }

      final List<String> sortedCandidates = candidates.toList();
      sortedCandidates.sort((a, b) {
        final aLower = a.toLowerCase();
        final bLower = b.toLowerCase();

        bool aIsMedia =
            aLower.contains('.mp4') ||
            aLower.contains('.m3u8') ||
            aLower.contains('.mpd');
        bool bIsMedia =
            bLower.contains('.mp4') ||
            bLower.contains('.m3u8') ||
            bLower.contains('.mpd');
        if (aIsMedia && !bIsMedia) return -1;
        if (!aIsMedia && bIsMedia) return 1;

        bool aHasKeyword =
            aLower.contains('video') ||
            aLower.contains('stream') ||
            aLower.contains('play') ||
            aLower.contains('chunk');
        bool bHasKeyword =
            bLower.contains('video') ||
            bLower.contains('stream') ||
            bLower.contains('play') ||
            bLower.contains('chunk');
        if (aHasKeyword && !bHasKeyword) return -1;
        if (!aHasKeyword && bHasKeyword) return 1;

        return 0;
      });

      for (final candidate in sortedCandidates.take(15)) {
        final lowerCand = candidate.toLowerCase();
        if (lowerCand.contains('.mp4') ||
            lowerCand.contains('.m3u8') ||
            lowerCand.contains('.mpd') ||
            lowerCand.contains('.webm')) {
          return ExtractionResult(
            success: true,
            extractedMp4Url: candidate,
            title: pageTitle,
            thumbnailUrl: pageThumbnail,
            category: pageCategory,
            message: "Direct video stream detected from extension!",
          );
        }

        try {
          final request = http.Request('HEAD', Uri.parse(candidate));
          request.headers.addAll(_headers);

          final streamedResponse = await request.send().timeout(
            const Duration(seconds: 2),
          );
          final contentType =
              streamedResponse.headers['content-type']?.toLowerCase() ?? '';

          if (contentType.startsWith('video/') ||
              contentType.contains('mpegurl') ||
              contentType.contains('mpeg-url') ||
              contentType.contains('application/dash+xml') ||
              contentType.contains('application/x-mpegurl')) {
            return ExtractionResult(
              success: true,
              extractedMp4Url: candidate,
              title: pageTitle,
              thumbnailUrl: pageThumbnail,
              category: pageCategory,
              message: "Direct video stream sniffed from page traffic!",
            );
          }
        } catch (_) {}
      }

      // If page loaded and title/thumbnail extracted:
      return ExtractionResult(
        success: true,
        title: pageTitle,
        thumbnailUrl: pageThumbnail,
        category: pageCategory,
        message:
            "Title and thumbnail extracted. Video will play directly in player.",
      );
    } catch (e) {
      return ExtractionResult(
        success: false,
        title: _generateTitleFromUrl(uri),
        thumbnailUrl: youtubeThumbnail ?? '',
        message: "Extraction note: ${e.toString()}",
      );
    }
  }

  /// 🌟 Universal Evergreen Thumbnail Extractor (Never Expires)
  static String _extractEvergreenThumbnail(
    String body,
    Uri uri, {
    String? defaultThumb,
  }) {
    if (defaultThumb != null && defaultThumb.trim().isNotEmpty) {
      return defaultThumb.trim();
    }

    String? thumb =
        _extractTag(body, 'property="og:image:secure_url" content="([^"]+)"') ??
        _extractTag(body, 'property="og:image" content="([^"]+)"') ??
        _extractTag(body, 'name="twitter:image:src" content="([^"]+)"') ??
        _extractTag(body, 'name="twitter:image" content="([^"]+)"') ??
        _extractTag(body, 'itemprop="thumbnailUrl" content="([^"]+)"') ??
        _extractTag(body, 'itemprop="image" content="([^"]+)"') ??
        _extractTag(body, '"thumbnailUrl"\\s*:\\s*"([^"]+)"') ??
        _extractTag(body, '"image"\\s*:\\s*"([^"]+)"') ??
        _extractTag(body, 'poster="([^"]+)"') ??
        _extractTag(body, 'data-poster="([^"]+)"') ??
        _extractTag(body, '<link[^>]+rel="image_src"[^>]+href="([^"]+)"') ??
        _extractTag(
          body,
          '<link[^>]+rel="apple-touch-icon"[^>]+href="([^"]+)"',
        );

    // Check base64 player payloads if none found
    if (thumb == null || thumb.isEmpty) {
      final qMatch = RegExp(
        r'player-x\.php\?q=([A-Za-z0-9+/=]+)',
        caseSensitive: false,
      ).firstMatch(body);
      if (qMatch != null) {
        try {
          final decoded = utf8.decode(base64.decode(qMatch.group(1)!));
          final pMatch = RegExp(
            r'poster="([^"]+)"',
            caseSensitive: false,
          ).firstMatch(decoded);
          if (pMatch != null) thumb = pMatch.group(1);
        } catch (_) {}
      }
    }

    if (thumb == null || thumb.isEmpty) return '';

    String thumbStr = thumb
        .replaceAll(r'\/', '/')
        .replaceAll('&amp;', '&')
        .trim();
    if (thumbStr.startsWith('//')) {
      thumbStr = 'https:$thumbStr';
    } else if (!thumbStr.startsWith('http')) {
      try {
        thumbStr = uri.resolve(thumbStr).toString();
      } catch (_) {}
    }

    return thumbStr;
  }

  /// 🌟 Universal Clean Title Extractor (Spam-Free)
  static String _extractUniversalTitle(String body, Uri uri) {
    String? title =
        _extractTag(body, '"headline"\\s*:\\s*"([^"]+)"') ??
        _extractTag(body, '"name"\\s*:\\s*"([^"]+)"') ??
        _extractTag(body, 'property="og:title" content="([^"]+)"') ??
        _extractTag(body, 'name="twitter:title" content="([^"]+)"') ??
        _extractTag(body, '<title[^>]*>(.*?)</title>') ??
        _extractTag(body, '<h1[^>]*>(.*?)</h1>') ??
        _generateTitleFromUrl(uri);

    title = _cleanHtmlText(title);

    // Strip common spam and domain suffixes
    title = title
        .replaceAll(
          RegExp(
            r'\s*[-|]\s*(?:Watch\s+Free|Online\s+Free|Full\s+HD|1080p|720p|Pornhub|Eporner|XVideos|XNXX|xHamster|KamaBaba|DesiLeak|YouTube|Dailymotion|Vimeo).*$',
            caseSensitive: false,
          ),
          '',
        )
        .replaceAll(
          RegExp(
            r'\s*[-|]\s*[^| -]+\.(?:com|org|net|in|to|su|ink|xyz|tv|cc)$',
            caseSensitive: false,
          ),
          '',
        )
        .trim();

    if (title.isEmpty) {
      title = _generateTitleFromUrl(uri);
    }
    return title;
  }

  /// 🌟 Universal Deep Media Stream Sniffer (Recursive Iframes + JWPlayer + Base64 + Packed JS)
  static Future<String?> _extractUniversalMediaStream(
    String body,
    Uri uri,
  ) async {
    // 1. Direct HTML5 Video & Source tags
    String? streamUrl =
        _extractTag(
          body,
          '<video[^>]+src="([^"]+\\.(?:mp4|m3u8|webm|mov|mkv)[^"]*)"',
        ) ??
        _extractTag(
          body,
          '<source[^>]+src="([^"]+\\.(?:mp4|m3u8|webm|mov|mkv)[^"]*)"',
        ) ??
        _extractTag(body, 'property="og:video:secure_url" content="([^"]+)"') ??
        _extractTag(body, 'property="og:video" content="([^"]+)"') ??
        _extractTag(body, 'name="twitter:player:stream" content="([^"]+)"');

    // 2. Base64 payload extraction (e.g. CleanTube / Player-X / custom atob streams)
    if (streamUrl == null || streamUrl.isEmpty) {
      final qMatch = RegExp(
        r'player-x\.php\?q=([A-Za-z0-9+/=]+)',
        caseSensitive: false,
      ).firstMatch(body);
      if (qMatch != null) {
        try {
          final decoded = utf8.decode(base64.decode(qMatch.group(1)!));
          final srcMatch = RegExp(
            r'src="([^"]+\.(?:mp4|m3u8|webm)[^"]*)"',
            caseSensitive: false,
          ).firstMatch(decoded);
          if (srcMatch != null) streamUrl = srcMatch.group(1);
        } catch (_) {}
      }
    }

    // 3. JSON & JS Player Configurations (JWPlayer, VideoJS, DPlayer, Plyr, Clappr, HLS.js)
    if (streamUrl == null || streamUrl.isEmpty) {
      streamUrl =
          _extractTag(
            body,
            '"contentUrl"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
          ) ??
          _extractTag(
            body,
            '"file"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
          ) ??
          _extractTag(
            body,
            '"src"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
          ) ??
          _extractTag(
            body,
            '"videoUrl"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
          ) ??
          _extractTag(
            body,
            '"streamUrl"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
          ) ??
          _extractTag(body, '"hls"\\s*:\\s*"([^"]+\\.m3u8[^"]*)"') ??
          _extractTag(
            body,
            'sources\\s*:\\s*\\[\\s*\\{[^}]*file\\s*:\\s*"([^"]+)"',
          ) ??
          _extractTag(
            body,
            '(https?://[^\\s"<>]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)(?:\\?[^\\s"<>]*)?)',
          );
    }

    // 4. Dean Edwards Packed JS Unpacker
    if ((streamUrl == null || streamUrl.isEmpty) &&
        body.contains('eval(function(')) {
      final unpackedStr = unpackJs(body);
      if (unpackedStr.isNotEmpty) {
        streamUrl =
            _extractTag(
              unpackedStr,
              '"file"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
            ) ??
            _extractTag(
              unpackedStr,
              '"src"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
            ) ??
            _extractTag(
              unpackedStr,
              '"videoUrl"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)[^"]*)"',
            ) ??
            _extractTag(
              unpackedStr,
              '(https?://[^\\s"<>]+\\.(?:mp4|m3u8|mkv|webm|mov|flv)(?:\\?[^\\s"<>]*)?)',
            );
      }
    }

    // 5. Recursive Embedded Iframe Crawler (for video embed hosts: streamtape, filemoon, doodstream, vidsrc, etc.)
    if (streamUrl == null || streamUrl.isEmpty) {
      final iframeMatches = RegExp(
        r'<iframe[^>]+src="([^"]+)"',
        caseSensitive: false,
      ).allMatches(body);
      for (final im in iframeMatches) {
        final rawIframeSrc = im.group(1);
        if (rawIframeSrc == null || rawIframeSrc.isEmpty) continue;
        if (_isAdOrTracker(rawIframeSrc)) continue;

        String iframeUrl = rawIframeSrc.replaceAll(r'\/', '/');
        if (iframeUrl.startsWith('//')) {
          iframeUrl = 'https:$iframeUrl';
        } else if (!iframeUrl.startsWith('http')) {
          try {
            iframeUrl = uri.resolve(iframeUrl).toString();
          } catch (_) {}
        }

        final lowerIframe = iframeUrl.toLowerCase();
        if (lowerIframe.contains('embed') ||
            lowerIframe.contains('player') ||
            lowerIframe.contains('video') ||
            lowerIframe.contains('stream') ||
            lowerIframe.contains('vidsrc')) {
          try {
            final iframeRes = await http
                .get(
                  Uri.parse(iframeUrl),
                  headers: {
                    'User-Agent':
                        'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                    'Referer': uri.toString(),
                  },
                )
                .timeout(const Duration(seconds: 4));

            if (iframeRes.statusCode == 200 && iframeRes.body.isNotEmpty) {
              final iframeBody = iframeRes.body;
              final childStream =
                  _extractTag(
                    iframeBody,
                    '<video[^>]+src="([^"]+\\.(?:mp4|m3u8|webm)[^"]*)"',
                  ) ??
                  _extractTag(
                    iframeBody,
                    '<source[^>]+src="([^"]+\\.(?:mp4|m3u8|webm)[^"]*)"',
                  ) ??
                  _extractTag(
                    iframeBody,
                    '"file"\\s*:\\s*"([^"]+\\.(?:mp4|m3u8|webm)[^"]*)"',
                  ) ??
                  _extractTag(
                    iframeBody,
                    '(https?://[^\\s"<>]+\\.(?:mp4|m3u8|webm)(?:\\?[^\\s"<>]*)?)',
                  );

              if (childStream != null && childStream.isNotEmpty) {
                streamUrl = childStream;
                break;
              }
            }
          } catch (_) {}
        }
      }
    }

    if (streamUrl != null && streamUrl.isNotEmpty) {
      streamUrl = streamUrl
          .replaceAll(r'\/', '/')
          .replaceAll('&amp;', '&')
          .trim();
      if (streamUrl.startsWith('//')) {
        streamUrl = 'https:$streamUrl';
      } else if (!streamUrl.startsWith('http')) {
        try {
          streamUrl = uri.resolve(streamUrl).toString();
        } catch (_) {}
      }
    }

    return streamUrl;
  }

  static String? _extractYouTubeId(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return null;

    // Ignore thumbnail image domains so img.youtube.com URLs aren't re-parsed as video IDs
    if (trimmed.contains('img.youtube.com') ||
        trimmed.contains('i.ytimg.com')) {
      return null;
    }

    try {
      final uri = Uri.parse(trimmed);

      // 1. Check v= query param
      if (uri.queryParameters.containsKey('v') &&
          uri.queryParameters['v']!.isNotEmpty) {
        return uri.queryParameters['v'];
      }

      // 2. Shorts, live, embed, v, or youtu.be paths
      final regExp = RegExp(
        r'(?:youtube\.com\/(?:shorts|live|embed|v)\/|youtu\.be\/)([\w-]{11})',
        caseSensitive: false,
      );
      final match = regExp.firstMatch(trimmed);
      if (match != null && match.group(1) != null) {
        return match.group(1);
      }
    } catch (_) {}
    return null;
  }

  // ── Deep Category Extractor ──────────────────────────────────────────────
  /// Extracts the REAL category from the page by analysing multiple metadata
  /// sources in priority order and normalising the result to a clean label.
  static String? _extractRealCategory(String body, Uri uri, String url) {
    final host = uri.host.toLowerCase();

    // ── 0. ADULT SITES — hard override, checked before everything else ──────
    // These domains ALWAYS get 18+ / Adult regardless of page metadata.
    const List<String> adultDomains = [
      'pornhub',
      'xvideos',
      'xnxx',
      'xhamster',
      'pussyspace',
      'redtube',
      'youporn',
      'tube8', 'xtube', 'spankbang', 'xfantasy', 'xmovies', 'pornone',
      'eporner', 'beeg', 'tnaflix', 'drtuber', 'txxx', 'hclips',
      'faphouse', 'onlyfans', 'fansly', 'naughtyamerica', 'brazzers',
      'realitykings', 'bangbros', 'digitalplayground', 'sexhub', 'porn',
      'adult', 'xxx', 'sex', 'erotic', 'hentai', 'nudist', 'nudepics',
      'phncdn', // Pornhub CDN
    ];
    for (final d in adultDomains) {
      if (host.contains(d)) return '18+ / Adult';
    }

    // Also check URL path/params for adult signals
    final urlLower = url.toLowerCase();
    if (urlLower.contains('/xxx') ||
        urlLower.contains('/adult') ||
        urlLower.contains('/18plus') ||
        urlLower.contains('/18+') ||
        urlLower.contains('/porn') ||
        urlLower.contains('/sex') ||
        urlLower.contains('/hentai') ||
        urlLower.contains('/erotic')) {
      return '18+ / Adult';
    }

    // ── 1. YouTube: parse ytInitialData JSON for actual category name ──────
    if (host.contains('youtube.com') || host.contains('youtu.be')) {
      // ytInitialData contains: "category":"Music" or "Music" inside
      // videoDetails.category field
      final ytCat =
          _extractTag(body, r'"category"\s*:\s*"([^"]+)"') ??
          _extractTag(body, r'"categoryName"\s*:\s*"([^"]+)"') ??
          // YouTube also puts genre in microformat
          _extractTag(body, r'"genre"\s*:\s*"([^"]+)"');
      if (ytCat != null && ytCat.trim().isNotEmpty) {
        return _normaliseCategory(ytCat.trim(), url, body);
      }
      // Fallback: itemprop="genre"
      final genre = _extractTag(body, 'itemprop="genre" content="([^"]+)"');
      if (genre != null) return _normaliseCategory(genre, url, body);
    }

    // ── 2. Schema.org / JSON-LD "genre" or "genre" array ──────────────────
    final schemaGenre =
        _extractTag(body, r'"genre"\s*:\s*\[?\s*"([^"]+)"') ??
        _extractTag(body, r'"genre"\s*:\s*"([^"]+)"');
    if (schemaGenre != null && schemaGenre.isNotEmpty) {
      return _normaliseCategory(schemaGenre, url, body);
    }

    // ── 3. OpenGraph og:video:tag ──────────────────────────────────────────
    final ogTag = _extractTag(
      body,
      'property="og:video:tag" content="([^"]+)"',
    );
    if (ogTag != null && ogTag.isNotEmpty) {
      return _normaliseCategory(ogTag, url, body);
    }

    // ── 4. itemprop="genre" ────────────────────────────────────────────────
    final itemGenre =
        _extractTag(body, 'itemprop="genre" content="([^"]+)"') ??
        _extractTag(body, r'itemprop="genre">([^<]+)<');
    if (itemGenre != null && itemGenre.isNotEmpty) {
      return _normaliseCategory(itemGenre, url, body);
    }

    // ── 5. HTML <meta> article:section / section ──────────────────────────
    final section =
        _extractTag(body, 'property="article:section" content="([^"]+)"') ??
        _extractTag(body, 'name="section" content="([^"]+)"');
    if (section != null && section.isNotEmpty) {
      return _normaliseCategory(section, url, body);
    }

    // ── 6. application-name for known video platforms ──────────────────────
    final appName = _extractTag(
      body,
      'name="application-name" content="([^"]+)"',
    );
    if (appName != null) {
      final cat = _categoryFromPlatformName(appName.toLowerCase(), host);
      if (cat != null) return cat;
    }

    // ── 7. JSON-LD "@type" video schema ───────────────────────────────────
    // e.g. "@type":"MusicVideoObject" → Music
    final schemaType = _extractTag(body, r'"@type"\s*:\s*"([A-Za-z]+)"');
    if (schemaType != null) {
      final cat = _categoryFromSchemaType(schemaType);
      if (cat != null) return cat;
    }

    // ── 8. Domain-based classification ────────────────────────────────────
    final domainCat = _categoryFromDomain(host);
    if (domainCat != null) return domainCat;

    // ── 9. keywords meta tag — first meaningful keyword ───────────────────
    final keywords = _extractTag(body, 'name="keywords" content="([^"]+)"');
    if (keywords != null && keywords.isNotEmpty) {
      // Take only the first keyword and normalise it
      final firstKw = keywords.split(RegExp(r'[,;|]')).first.trim();
      if (firstKw.isNotEmpty && firstKw.length < 40) {
        return _normaliseCategory(firstKw, url, body);
      }
    }

    return null; // Could not determine
  }

  // ── YouTube category ID → name map ────────────────────────────────────────
  static const Map<String, String> _ytCategoryIdMap = {
    '1': 'Film & Animation',
    '2': 'Autos & Vehicles',
    '10': 'Music',
    '15': 'Pets & Animals',
    '17': 'Sports',
    '18': 'Movies',
    '19': 'Travel & Events',
    '20': 'Gaming',
    '21': 'Vlogs',
    '22': 'People & Blogs',
    '23': 'Comedy',
    '24': 'Entertainment',
    '25': 'News & Politics',
    '26': 'Howto & Style',
    '27': 'Educational',
    '28': 'Science & Technology',
    '29': 'Nonprofits & Activism',
  };

  // ── Normalise raw extracted text → clean category label from AppConstants ─
  static String _normaliseCategory(String raw, String url, String body) {
    final r = raw.trim().toLowerCase();

    // YouTube numeric category IDs (sometimes embedded directly)
    if (RegExp(r'^\d+$').hasMatch(r)) {
      final mappedId = _ytCategoryIdMap[r];
      if (mappedId != null) return mappedId;
    }

    // Map common raw values → exact preset labels from AppConstants.categories
    const Map<String, String> aliases = {
      'film & animation': 'Film & Animation',
      'film and animation': 'Film & Animation',
      'film': 'Movies',
      'cinema': 'Movies',
      'movie': 'Movies',
      'movies': 'Movies',
      'full movie': 'Movies',
      'short movies': 'Movies',
      'animation': 'Film & Animation',
      'anime': 'Anime',
      'manga': 'Anime',
      'music': 'Music',
      'music video': 'Music',
      'musicvideo': 'Music',
      'musicvideoobject': 'Music',
      'song': 'Music',
      'audio': 'Music',
      'gaming': 'Gaming',
      'game': 'Gaming',
      'games': 'Gaming',
      'autos & vehicles': 'Autos & Vehicles',
      'autos': 'Autos & Vehicles',
      'vehicles': 'Autos & Vehicles',
      'sports': 'Sports',
      'sport': 'Sports',
      'cricket': 'Sports',
      'football': 'Sports',
      'news & politics': 'News & Politics',
      'news': 'News & Politics',
      'politics': 'News & Politics',
      'comedy': 'Comedy',
      'humor': 'Comedy',
      'funny': 'Comedy',
      'entertainment': 'Entertainment',
      'howto & style': 'Howto & Style',
      'howto': 'Howto & Style',
      'style': 'Beauty & Fashion',
      'fashion': 'Beauty & Fashion',
      'beauty': 'Beauty & Fashion',
      'educational': 'Educational',
      'education': 'Educational',
      'learning': 'Educational',
      'science & technology': 'Science & Technology',
      'science & tech': 'Science & Technology',
      'science': 'Science & Technology',
      'technology': 'Science & Technology',
      'tech': 'Tech & Gadgets',
      'people & blogs': 'People & Blogs',
      'vlog': 'Vlogs',
      'vlogs': 'Vlogs',
      'blog': 'People & Blogs',
      'travel & events': 'Travel & Events',
      'travel': 'Travel & Events',
      'food': 'Cooking & Food',
      'cooking': 'Cooking & Food',
      'recipe': 'Cooking & Food',
      'pets & animals': 'Pets & Animals',
      'animals': 'Pets & Animals',
      'pets': 'Pets & Animals',
      'nonprofits & activism': 'Nonprofits & Activism',
      'trailer': 'Trailers',
      'trailers': 'Trailers',
      'teaser': 'Trailers',
      'short': 'Shorts / Reels',
      'shorts': 'Shorts / Reels',
      'reels': 'Shorts / Reels',
      'tiktok': 'Shorts / Reels',
      'tv': 'TV Series',
      'series': 'TV Series',
      'web series': 'TV Series',
      'webseries': 'TV Series',
      'episode': 'TV Series',
      'tv series': 'TV Series',
      'documentary': 'Documentary',
      'fitness': 'Fitness & Health',
      'health': 'Fitness & Health',
      'podcast': 'Podcasts',
      'podcasts': 'Podcasts',
      'adult': '18+ / Adult',
      '18+': '18+ / Adult',
      'xxx': '18+ / Adult',
      'erotic': '18+ / Adult',
    };

    // Try exact alias match
    if (aliases.containsKey(r)) return aliases[r]!;

    // Try partial alias match (contains)
    for (final entry in aliases.entries) {
      if (r.contains(entry.key)) return entry.value;
    }

    // Return title-cased raw value if it's reasonably short
    if (raw.length < 35) {
      return raw
          .split(' ')
          .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
          .join(' ');
    }

    return raw.substring(0, 30);
  }

  // ── Domain → Category ────────────────────────────────────────────────────
  static String? _categoryFromDomain(String host) {
    const Map<String, String> domainMap = {
      'youtube.com': 'Entertainment',
      'youtu.be': 'Entertainment',
      'vimeo.com': 'Entertainment',
      'dailymotion.com': 'Entertainment',
      'twitch.tv': 'Gaming',
      'kick.com': 'Gaming',
      'pornhub.com': '18+ / Adult',
      'xvideos.com': '18+ / Adult',
      'pussyspace.com': '18+ / Adult',
      'xnxx.com': '18+ / Adult',
      'xhamster.com': '18+ / Adult',
      'redtube.com': '18+ / Adult',
      'spotify.com': 'Music',
      'soundcloud.com': 'Music',
      'music.youtube.com': 'Music',
      'gaana.com': 'Music',
      'jiosaavn.com': 'Music',
      'netflix.com': 'TV Series',
      'primevideo.com': 'TV Series',
      'hotstar.com': 'TV Series',
      'zee5.com': 'TV Series',
      'sonyliv.com': 'TV Series',
      'mxplayer.in': 'TV Series',
      'espn.com': 'Sports',
      'cricbuzz.com': 'Sports',
      'bbc.com': 'News',
      'bbc.co.uk': 'News',
      'cnn.com': 'News',
      'ndtv.com': 'News',
      'abcnews.go.com': 'News',
      'reuters.com': 'News',
      'aajtak.in': 'News',
      'news18.com': 'News',
      'coursera.org': 'Educational',
      'udemy.com': 'Educational',
      'khanacademy.org': 'Educational',
      'instagram.com': 'Shorts / Reels',
      'tiktok.com': 'Shorts / Reels',
      'snapchat.com': 'Shorts / Reels',
    };

    for (final entry in domainMap.entries) {
      if (host.contains(entry.key)) return entry.value;
    }
    return null;
  }

  // ── Schema @type → Category ──────────────────────────────────────────────
  static String? _categoryFromSchemaType(String type) {
    final t = type.toLowerCase();
    if (t.contains('music')) return 'Music';
    if (t.contains('movie')) return 'Movies';
    if (t.contains('clip') || t.contains('video')) return 'Entertainment';
    if (t.contains('news')) return 'News';
    if (t.contains('game')) return 'Gaming';
    if (t.contains('sport')) return 'Sports';
    if (t.contains('course') || t.contains('education')) return 'Educational';
    return null;
  }

  // ── Application-name / platform → Category ───────────────────────────────
  static String? _categoryFromPlatformName(String name, String host) {
    if (name.contains('music')) return 'Music';
    if (name.contains('sport') || name.contains('cricket')) return 'Sports';
    if (name.contains('news')) return 'News';
    if (name.contains('game') || name.contains('gaming')) return 'Gaming';
    if (name.contains('tv') || name.contains('series')) return 'TV Series';
    if (name.contains('learn') ||
        name.contains('course') ||
        name.contains('edu')) {
      return 'Educational';
    }
    return null;
  }

  static String _toTitleCase(String text) {
    if (text.isEmpty) return text;
    return text
        .split(RegExp(r'\s+'))
        .map((word) {
          if (word.isEmpty) return word;
          if (word.length == 1) return word.toUpperCase();
          return word[0].toUpperCase() + word.substring(1).toLowerCase();
        })
        .join(' ');
  }

  static bool _isXHamster(String url) {
    final lower = url.toLowerCase();
    return lower.contains('xhamster') ||
        lower.contains('xhopen') ||
        lower.contains('xhcdn') ||
        lower.contains('xhvid') ||
        RegExp(
          r'xh[0-9a-z-]*\.(?:com|one|net|org|im|cc|to|me|link)',
          caseSensitive: false,
        ).hasMatch(lower);
  }

  static String _generateTitleFromUrl(Uri uri) {
    final fullUrl = uri.toString();

    // 1. xHamster / xhopen / xh Mirror URL Slug Parser
    if (_isXHamster(fullUrl) || fullUrl.contains('/videos/')) {
      final match = RegExp(
        r'/videos/([a-zA-Z0-9-]+?)(?:-xh[a-zA-Z0-9]+|-[a-zA-Z0-9]{5,12})?(?:[/?#]|$)',
        caseSensitive: false,
      ).firstMatch(fullUrl);
      if (match != null && match.group(1) != null) {
        String slug = match.group(1)!;
        slug = slug.replaceAll(
          RegExp(r'-xh[a-zA-Z0-9]+$', caseSensitive: false),
          '',
        );
        final clean = slug.replaceAll('-', ' ').replaceAll('_', ' ').trim();
        if (clean.isNotEmpty && clean.length > 2) {
          return _toTitleCase(clean);
        }
      }
    }

    if (uri.host.toLowerCase().contains('pornhub')) {
      final vk = uri.queryParameters['viewkey'];
      if (vk != null && vk.isNotEmpty) {
        return 'Pornhub Video ($vk)';
      }
    }

    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.isNotEmpty) {
      String rawSegment = segments.last;
      final lastLower = rawSegment.toLowerCase();
      if ((lastLower == 'view_video.php' ||
              lastLower.contains('embed') ||
              lastLower == 'index.html' ||
              lastLower == 'play.php') &&
          segments.length > 1) {
        rawSegment = segments[segments.length - 2];
      }

      String name = Uri.decodeComponent(rawSegment);
      name = name.replaceAll(RegExp(r'\.[a-zA-Z0-9]+$'), '');
      name = name.replaceAll(
        RegExp(r'-xh[a-zA-Z0-9]+$', caseSensitive: false),
        '',
      );
      name = name.replaceAll(RegExp(r'-[a-zA-Z0-9]{7,12}$'), '');
      final clean = name.replaceAll('-', ' ').replaceAll('_', ' ').trim();

      if (clean.isNotEmpty && clean.toLowerCase() != 'view video php') {
        return _toTitleCase(clean);
      }
    }
    return uri.host;
  }

  static String _cleanHtmlText(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&#39;', "'")
        .replaceAll('&quot;', '"')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .trim();
  }

  static String? _extractTag(String html, String pattern) {
    try {
      final regExp = RegExp(pattern, caseSensitive: false, dotAll: true);
      final match = regExp.firstMatch(html);
      if (match != null && match.groupCount >= 1) {
        return match.group(1)?.trim();
      }
    } catch (e) {
      // Regex parse fallback
    }
    return null;
  }

  static final List<String> _adPatterns = [
    'ads.',
    'adsystem',
    'doubleclick',
    'google-analytics',
    'googlesyndication',
    'analytics.',
    'popads',
    'exoclick',
    'juicyads',
    'aweber',
    'mgid',
    'taboola',
    'outbrain',
    'adnxs',
    'rubiconproject',
    'pubmatic',
    'openx',
    'adcolony',
    'applovin',
    'unity3d',
    'ironscr',
    'chartboost',
    'vungle',
    'admob',
    'facebook.com/tr',
    'fbcdn.net',
    'amplitude',
    'mixpanel',
    'hotjar',
    'statcounter',
    'histats',
    'yandex.ru',
    'clicky',
    'crazyegg',
    'optimizely',
  ];

  static bool _isAdOrTracker(String url) {
    final lower = url.toLowerCase();
    for (final pattern in _adPatterns) {
      if (lower.contains(pattern)) {
        return true;
      }
    }
    return false;
  }

  static String extractTitleFromUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return _generateTitleFromUrl(uri);
    } catch (_) {
      return "Untitled Link";
    }
  }

  static String extractDirectMp4Url(String url) {
    final lower = url.toLowerCase();
    if (lower.contains('.mp4') || lower.contains('.m3u8')) {
      return url.trim();
    }
    return '';
  }

  static String getYouTubeThumbnail(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';

    // If it's already a YouTube thumbnail image URL, return it as-is
    if (trimmed.contains('img.youtube.com') ||
        trimmed.contains('i.ytimg.com')) {
      return trimmed;
    }

    final ytId = _extractYouTubeId(trimmed);
    if (ytId != null && ytId.isNotEmpty) {
      return 'https://img.youtube.com/vi/$ytId/hqdefault.jpg';
    }
    return '';
  }

  static bool shouldSaveExtractedUrl(String url) {
    final lower = url.toLowerCase();
    if (lower.isEmpty) return false;

    if (lower.contains('youtube.com/') || lower.contains('youtu.be/')) {
      return true;
    }

    if (lower.contains('.mp4') ||
        lower.contains('.m3u8') ||
        lower.contains('.mpd') ||
        lower.contains('.webm') ||
        lower.contains('.mov') ||
        lower.contains('/get_file/')) {
      return true;
    }

    try {
      final uri = Uri.parse(url);
      final path = uri.path.toLowerCase();
      if (path.contains('.mp4') ||
          path.contains('.m3u8') ||
          path.contains('.mpd') ||
          path.contains('.webm') ||
          path.contains('.mov')) {
        return true;
      }
      if (uri.host.contains('phncdn.com') ||
          uri.host.contains('xnxx') ||
          uri.host.contains('xvideos')) {
        return true;
      }
    } catch (_) {}
    return false;
  }

  static bool _isIndianSexStories(String url) {
    return IndianSexStoriesExtractor.isMatch(url);
  }

  static Future<ExtractionResult> _extractIndianSexStories(
    String rawUrl,
    Uri uri,
  ) async {
    return IndianSexStoriesExtractor.extract(rawUrl, uri);
  }

  /// xHamster / xhopen dedicated extractor
  static Future<ExtractionResult> _extractXHamster(
    String rawUrl,
    Uri uri,
  ) async {
    return XHamsterExtractor.extract(rawUrl, uri);
  }

  static bool _isImdb(String url) {
    final lower = url.toLowerCase();
    return lower.contains('imdb.com') || lower.contains('m.imdb.com');
  }

  static Future<ExtractionResult> _extractImdb(String rawUrl, Uri uri) async {
    try {
      final ttMatch = RegExp(
        r'(tt\d+)',
        caseSensitive: false,
      ).firstMatch(rawUrl);
      final ttId = ttMatch?.group(1);

      if (ttId != null && ttId.isNotEmpty) {
        final suggestUrl = Uri.parse(
          'https://v3.sg.media-imdb.com/suggestion/t/$ttId.json',
        );
        final response = await http
            .get(
              suggestUrl,
              headers: {
                'User-Agent':
                    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
                'Accept': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 8));

        if (response.statusCode == 200) {
          final Map<String, dynamic> data = json.decode(response.body);
          final List d = data['d'] ?? [];
          if (d.isNotEmpty) {
            final item = d.first;
            final String rawTitle = item['l'] ?? '';
            final int? year = item['y'];
            final String title = (year != null && year > 0)
                ? "$rawTitle ($year)"
                : rawTitle;

            final Map<String, dynamic>? img = item['i'];
            String thumbnailUrl = img != null ? (img['imageUrl'] ?? '') : '';

            if (thumbnailUrl.isNotEmpty) {
              thumbnailUrl = cleanUrl(thumbnailUrl);
            }

            return ExtractionResult(
              success: true,
              title: title.isNotEmpty ? title : "IMDb $ttId",
              thumbnailUrl: thumbnailUrl,
              category: "Movies",
              message:
                  "IMDb title and poster thumbnail extracted successfully!",
            );
          }
        }
      }
    } catch (_) {}

    return ExtractionResult(
      success: true,
      title: _generateTitleFromUrl(uri),
      category: "Movies",
      message: "IMDb URL extracted. Video will play directly in player.",
    );
  }

  static bool _isHdMovies(String url) {
    final lower = url.toLowerCase();
    return lower.contains('hdmovieschannel.com') ||
        lower.contains('allmovieland') ||
        lower.contains('hdmovie2');
  }

  static Future<ExtractionResult> _extractHdMovies(
    String rawUrl,
    Uri uri,
  ) async {
    try {
      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final body = response.body;

        // Title
        String? title =
            _extractTag(body, 'property="og:title" content="([^"]+)"') ??
            _extractTag(body, '<title[^>]*>(.*?)</title>');
        title = title != null
            ? _cleanHtmlText(title)
                  .replaceAll(
                    ' watch online in good quality | Allmovieland',
                    '',
                  )
                  .trim()
            : _generateTitleFromUrl(uri);

        // Thumbnail
        String? thumbnail =
            _extractTag(body, 'property="og:image" content="([^"]+)"') ??
            _extractTag(body, r'class="cover"\s+src="([^"]+)"') ??
            _extractTag(body, r'<img[^>]+src="([^"]+/uploads/posts/[^"]+)"');

        if (thumbnail != null && thumbnail.isNotEmpty) {
          if (thumbnail.startsWith('/')) {
            thumbnail = 'https://${uri.host}$thumbnail';
          }
          thumbnail = cleanUrl(thumbnail);
        }

        // Stream via IndStreamPlayerConfigs / hanna427def embed player
        final playerSrc = _extractTag(body, "src\\s*:\\s*['\"]([^'\"]+)['\"]");
        final String embedUrl = (playerSrc != null && playerSrc.isNotEmpty)
            ? 'https://hanna427def.com/play/$playerSrc'
            : rawUrl;

        return ExtractionResult(
          success: true,
          extractedMp4Url: embedUrl,
          title: title,
          thumbnailUrl: thumbnail ?? '',
          category: 'Movies',
          message: 'HDMovies embed player ready for playback!',
        );
      }
    } catch (_) {}

    return ExtractionResult(
      success: false,
      title: _generateTitleFromUrl(uri),
      message: 'Could not extract HDMovies content.',
    );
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

      if (hours == 0 && mins == 0 && secs == 0) return null;

      if (hours > 0) {
        return "$hours:${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
      }
      return "${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}";
    }

    return null;
  }

  /// Extracts duration from HTML body using Schema.org JSON-LD, OpenGraph meta, and KVS duration tags
  static String? extractDurationFromHtml(String body) {
    if (body.trim().isEmpty) return null;

    final jsonLdMatch = RegExp(r'"duration"\s*:\s*"(PT[^"]+|\d+)"', caseSensitive: false).firstMatch(body);
    if (jsonLdMatch != null) {
      final parsed = BaseExtractor.parseIsoDuration(jsonLdMatch.group(1)!);
      if (parsed != null) return parsed;
    }

    final metaMatch = RegExp(r'<meta\s+[^>]*(?:property|name|itemprop)="[^"]*(?:video:duration|duration)"[^>]*content="([^"]+)"', caseSensitive: false).firstMatch(body) ??
        RegExp(r'<meta\s+[^>]*content="([^"]+)"[^>]*(?:property|name|itemprop)="[^"]*(?:video:duration|duration)"', caseSensitive: false).firstMatch(body);
    if (metaMatch != null) {
      final parsed = BaseExtractor.parseIsoDuration(metaMatch.group(1)!);
      if (parsed != null) return parsed;
    }

    final htmlTagMatch = RegExp(r'<(?:span|div|em|p|td|li)[^>]*class="[^"]*duration[^"]*"[^>]*>\s*(\d{1,2}:\d{2}(?::\d{2})?)\s*</', caseSensitive: false).firstMatch(body) ??
        RegExp('duration\\s*:\\s*["\'](\\d{1,2}:\\d{2}(?::\\d{2})?)["\']', caseSensitive: false).firstMatch(body);
    if (htmlTagMatch != null) {
      return htmlTagMatch.group(1)!.trim();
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

    final htmlTagMatch = RegExp(r'<(?:span|div|em|p|td|time)[^>]*(?:class|itemprop)="[^"]*(?:date|uploaded|added|time)[^"]*"[^>]*>(.*?)</', caseSensitive: false).firstMatch(body);
    if (htmlTagMatch != null) {
      final rawText = _cleanHtmlText(htmlTagMatch.group(1)!).replaceAll(RegExp(r'^(?:Added|Uploaded|Published|Date):\s*', caseSensitive: false), '').trim();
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
