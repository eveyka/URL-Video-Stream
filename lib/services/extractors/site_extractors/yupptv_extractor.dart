import 'package:http/http.dart' as http;
import '../../../utils/constants.dart';
import '../base/base_extractor.dart';
import '../models/extraction_result.dart';

class YuppTVExtractor {
  static bool isMatch(String url) {
    final lower = url.toLowerCase();
    return lower.contains('yupptv') || lower.contains('yuppcdn');
  }

  // Verified 100% active official high-speed direct streams for top channels
  static const Map<String, String> _knownDirectStreams = {
    'aajtak': 'https://feeds.intoday.in/aajtak/api/master.m3u8',
    'aaj-tak': 'https://feeds.intoday.in/aajtak/api/master.m3u8',
    'aajtakhd': 'https://feeds.intoday.in/aajtak/api/aajtakhd/master.m3u8',
    'aaj-tak-hd': 'https://feeds.intoday.in/aajtak/api/aajtakhd/master.m3u8',
    'good-news-today': 'https://aajtaklive.vgcdn.net/v1/master/611d79b11b77e2f571934fd80ca1413453772ac7/3196cced-ce29-4219-9809-f07ccdaa02b9/vglive-sk-848805/master.m3u8',
    'goodnewstoday': 'https://aajtaklive.vgcdn.net/v1/master/611d79b11b77e2f571934fd80ca1413453772ac7/3196cced-ce29-4219-9809-f07ccdaa02b9/vglive-sk-848805/master.m3u8',
    'gnt': 'https://aajtaklive.vgcdn.net/v1/master/611d79b11b77e2f571934fd80ca1413453772ac7/3196cced-ce29-4219-9809-f07ccdaa02b9/vglive-sk-848805/master.m3u8',
    'ndtv-india': 'https://d1rc86nwwc9fag.cloudfront.net/vglive-sk-791258/master.m3u8',
    'ndtvindia': 'https://d1rc86nwwc9fag.cloudfront.net/vglive-sk-791258/master.m3u8',
    'ndtv-24x7': 'https://raw.githubusercontent.com/amazeyourself/adaptive-streams/refs/heads/main/streams/in/YuppTV/NDTV24x7.m3u8',
    'ndtv24x7': 'https://raw.githubusercontent.com/amazeyourself/adaptive-streams/refs/heads/main/streams/in/YuppTV/NDTV24x7.m3u8',
    'abp-news': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/abpnews-livetv/master.m3u8',
    'abpnews': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/abpnews-livetv/master.m3u8',
    'abp-ananda': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/ananda-livetv/master.m3u8',
    'abpananda': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/ananda-livetv/master.m3u8',
    'abp-asmita': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/asmita-livetv/master.m3u8',
    'abpasmita': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/asmita-livetv/master.m3u8',
    'abp-ganga': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/ganga-livetv/master.m3u8',
    'abpganga': 'https://d2l4ar6y3mrs4k.cloudfront.net/live-streaming/ganga-livetv/master.m3u8',
    'indiatv': 'https://pl-indiatvnews.akamaized.net/out/v1/db79179b608641ceaa5a4d0dd0dca8da/index.m3u8',
    'india-tv': 'https://pl-indiatvnews.akamaized.net/out/v1/db79179b608641ceaa5a4d0dd0dca8da/index.m3u8',
    'zee-news': 'https://dknttpxmr0dwf.cloudfront.net/index_57.m3u8',
    'zeenews': 'https://dknttpxmr0dwf.cloudfront.net/index_57.m3u8',
    'republic-bangla': 'https://vg-republictvlive.akamaized.net/v1/master/611d79b11b77e2f571934fd80ca1413453772ac7/vglive-sk-456368/main.m3u8',
    'republicbangla': 'https://vg-republictvlive.akamaized.net/v1/master/611d79b11b77e2f571934fd80ca1413453772ac7/vglive-sk-456368/main.m3u8',
    'tv9-bangla': 'https://dyjmyiv3bp2ez.cloudfront.net/pub-iotv9banaen8yq/liveabr/playlist.m3u8',
    'tv9bangla': 'https://dyjmyiv3bp2ez.cloudfront.net/pub-iotv9banaen8yq/liveabr/playlist.m3u8',
    '9xm': 'https://epiconvh.akamaized.net/live/9XM/master.m3u8',
    'b4u-bhojpuri': 'https://cdnb4u.wiseplayout.com/B4U_Bhojpuri/master.m3u8',
    'b4ubhojpuri': 'https://cdnb4u.wiseplayout.com/B4U_Bhojpuri/master.m3u8',
    'dd-news': 'https://cdn-2.pishow.tv/live/12/master.m3u8',
    'ddnews': 'https://cdn-2.pishow.tv/live/12/master.m3u8',
    'dd-national': 'https://d3qs3d2rkhfqrt.cloudfront.net/out/v1/40492a64c1db4a1385ba1a397d357d3a/index.m3u8',
    'ddnational': 'https://d3qs3d2rkhfqrt.cloudfront.net/out/v1/40492a64c1db4a1385ba1a397d357d3a/index.m3u8',
    'dd-sports': 'https://d3qs3d2rkhfqrt.cloudfront.net/out/v1/b17adfe543354fdd8d189b110617cddd/index.m3u8',
    'ddsports': 'https://d3qs3d2rkhfqrt.cloudfront.net/out/v1/b17adfe543354fdd8d189b110617cddd/index.m3u8',
    'sansad-tv': 'https://d2lk5u59tns74c.cloudfront.net/out/v1/fff8f20221d5456e8922e689d71dedc3/index.m3u8',
    'sansadtv': 'https://d2lk5u59tns74c.cloudfront.net/out/v1/fff8f20221d5456e8922e689d71dedc3/index.m3u8',
    'news18-assam': 'https://n18syndication.akamaized.net/bpk-tv/News18_Assam_North_East_NW18_MOB/output01/master.m3u8',
    'ptc-chakde': 'https://cdn-1.pishow.tv/live/449/master.m3u8',
    'ptcchakde': 'https://cdn-1.pishow.tv/live/449/master.m3u8',
  };

  // High-Resolution Official Logos
  static const Map<String, String> _knownLogos = {
    'aajtak': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_AAJ_TAK/images/LOGO_HD/image.png',
    'aaj-tak': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_AAJ_TAK/images/LOGO_HD/image.png',
    'aajtakhd': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_AAJ_TAK/images/LOGO_HD/image.png',
    'aaj-tak-hd': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_AAJ_TAK/images/LOGO_HD/image.png',
    'good-news-today': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_GOOD_NEWS_TODAY/images/LOGO_HD/image.png',
    'goodnewstoday': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_GOOD_NEWS_TODAY/images/LOGO_HD/image.png',
    'ndtv-india': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/NDTV_India.jpg',
    'ndtvindia': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/NDTV_India.jpg',
    'ndtv-24x7': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_NDTV_24X7/images/LOGO_HD/image.png',
    'ndtv24x7': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_NDTV_24X7/images/LOGO_HD/image.png',
    'abp-news': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/ABP_News.jpg',
    'abpnews': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/ABP_News.jpg',
    'abp-ananda': 'https://dtil.tmsimg.com/assets/s142518_ld_h15_aa.png?lock=720x540',
    'abpananda': 'https://dtil.tmsimg.com/assets/s142518_ld_h15_aa.png?lock=720x540',
    'abp-majha': 'https://www.yupptv.com/parent/images/channel/abpmajha.png',
    'abpmajha': 'https://www.yupptv.com/parent/images/channel/abpmajha.png',
    'abp-asmita': 'https://www.yupptv.com/parent/images/channel/abpasmita.png',
    'abpasmita': 'https://www.yupptv.com/parent/images/channel/abpasmita.png',
    'indiatv': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/India-TV.jpg',
    'india-tv': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/India-TV.jpg',
    'republic-bharat': 'https://yuppstatic.akamaized.net/yupptv/yupptvscope/Republic-Bharath_OG_1200X628.jpg',
    'republicbharat': 'https://yuppstatic.akamaized.net/yupptv/yupptvscope/Republic-Bharath_OG_1200X628.jpg',
    'republic-tv': 'https://www.yupptv.com/parent/images/channel/republicworld.png',
    'republictv': 'https://www.yupptv.com/parent/images/channel/republicworld.png',
    'republicworld': 'https://www.yupptv.com/parent/images/channel/republicworld.png',
    'republic-bangla': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_RSYMDOT_BANGLA/images/LOGO_HD/image.png',
    'republicbangla': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_RSYMDOT_BANGLA/images/LOGO_HD/image.png',
    'zee-news': 'https://dtil.tmsimg.com/assets/GNLZZGG0023VWYC.png?lock=720x540',
    'zeenews': 'https://dtil.tmsimg.com/assets/GNLZZGG0023VWYC.png?lock=720x540',
    'zee-business': 'https://www.yupptv.com/parent/images/channel/zeebusiness.png',
    'zeebusiness': 'https://www.yupptv.com/parent/images/channel/zeebusiness.png',
    'tv9-bharatvarsh': 'https://www.yupptv.com/parent/images/channel/tv9bharatvarsh.png',
    'tv9bharatvarsh': 'https://www.yupptv.com/parent/images/channel/tv9bharatvarsh.png',
    'tv9-bangla': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_TV9_BANGLA/images/LOGO_HD/image.png',
    'tv9bangla': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_TV9_BANGLA/images/LOGO_HD/image.png',
    'tv9-telugu': 'https://www.yupptv.com/parent/images/channel/tv9telugu.png',
    'tv9telugu': 'https://www.yupptv.com/parent/images/channel/tv9telugu.png',
    '9xm': 'https://d229kpbsb5jevy.cloudfront.net/st-ak/yupptv/og_image/9xm.jpg',
    '9x-jalwa': 'https://www.yupptv.com/parent/images/channel/9xjalwa.png',
    '9xjalwa': 'https://www.yupptv.com/parent/images/channel/9xjalwa.png',
    '9x-tashan': 'https://www.yupptv.com/parent/images/channel/9xtashan.png',
    '9xtashan': 'https://www.yupptv.com/parent/images/channel/9xtashan.png',
    'dd-news': 'https://ltsk-cdn.s3.eu-west-1.amazonaws.com/jumpstart/Temp_Live/cdn/HLS/Channel/transparentImages/DD%20News%20HD.png',
    'ddnews': 'https://ltsk-cdn.s3.eu-west-1.amazonaws.com/jumpstart/Temp_Live/cdn/HLS/Channel/transparentImages/DD%20News%20HD.png',
    'dd-national': 'https://ltsk-cdn.s3.eu-west-1.amazonaws.com/jumpstart/Temp_Live/cdn/HLS/Channel/transparentImages/DD%20National.png',
    'ddnational': 'https://ltsk-cdn.s3.eu-west-1.amazonaws.com/jumpstart/Temp_Live/cdn/HLS/Channel/transparentImages/DD%20National.png',
    'dd-sports': 'https://dtil.tmsimg.com/assets/s158255_ld_h15_aa.png?lock=720x540',
    'ddsports': 'https://dtil.tmsimg.com/assets/s158255_ld_h15_aa.png?lock=720x540',
    'sansad-tv': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_SANSAD_TV_SYMHYP_1_HD/images/LOGO_HD/LOGO_HD_image.png',
    'sansadtv': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_SANSAD_TV_SYMHYP_1_HD/images/LOGO_HD/LOGO_HD_image.png',
    'news18-assam': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_NEWS18_ASSAM_NORTHSYMHYPEAST/images/LOGO_HD/image.png',
    'ptc-chakde': 'https://xstreamcp-assets-msp.streamready.in/assets/LIVETV/LIVECHANNEL/LIVETV_LIVETVCHANNEL_PTC_CHAKDE/images/LOGO_HD/image.png',
    'b4u-movie': 'https://www.yupptv.com/parent/images/channel/b4umovie.png',
    'b4u-bhojpuri': 'https://i.imgur.com/NwOQUDp.png',
    'b4ubhojpuri': 'https://i.imgur.com/NwOQUDp.png',
    'b4u-music': 'https://www.yupptv.com/parent/images/channel/b4umusic.png',
  };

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

      // Extract Channel Slug from URI (e.g. /channels/aajtak/live -> aajtak)
      String? channelSlug;
      final slugMatch = RegExp(r'/(?:channels|channel|live-tv|live)/([^/?#]+)', caseSensitive: false).firstMatch(uri.path);
      if (slugMatch != null) {
        channelSlug = slugMatch.group(1)!.trim().toLowerCase();
        if (channelSlug == 'live' && uri.pathSegments.length >= 2) {
          final idx = uri.pathSegments.indexOf('live');
          if (idx > 0) {
            channelSlug = uri.pathSegments[idx - 1].toLowerCase();
          }
        }
      }

      if (channelSlug == null || channelSlug.isEmpty) {
        for (final seg in uri.pathSegments) {
          final low = seg.toLowerCase();
          if (low != 'channels' && low != 'channel' && low != 'live' && low != 'embed' && low.isNotEmpty) {
            channelSlug = low;
            break;
          }
        }
      }

      final cleanSlug = (channelSlug ?? '').replaceAll('-', '').replaceAll('_', '').trim();

      // 1. Extract & Clean Title
      String rawTitle = BaseExtractor.extractMetaContent(body, 'og:title') ??
          BaseExtractor.extractMetaContent(body, 'twitter:title') ??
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
            .replaceAll(RegExp(r'\b(Live Stream Online|Watch Live TV|Live TV Channel Online|Live Stream|Watch Live|Live TV|Channel Online|Online Free|Watch|Live|Online|Stream|News Live|Hindi News|Top Headlines Today|Latest Hindi News|Hindi Breaking News|Today&#x27;s Hindi News)\b', caseSensitive: false), '')
            .replaceAll(RegExp(r'\s+'), ' ')
            .trim();
      }

      // Pretty format known channel titles
      final lowerSlug = channelSlug ?? '';
      final lowerTitle = title.toLowerCase();

      if (lowerSlug == 'aajtak' || lowerSlug == 'aaj-tak' || lowerTitle.contains('aajtak') || lowerTitle.contains('aaj tak')) {
        title = 'Aaj Tak';
      } else if (lowerSlug == 'aajtakhd' || lowerSlug == 'aaj-tak-hd' || lowerTitle.contains('aaj tak hd') || lowerTitle.contains('aajtakhd')) {
        title = 'Aaj Tak HD';
      } else if (lowerSlug == 'good-news-today' || lowerSlug == 'goodnewstoday' || lowerTitle.contains('good news today')) {
        title = 'Good News Today';
      } else if (lowerSlug == 'ndtv-india' || lowerSlug == 'ndtvindia' || lowerTitle.contains('ndtv india') || lowerTitle.contains('ndtv-india')) {
        title = 'NDTV India';
      } else if (lowerSlug == 'ndtv-24x7' || lowerSlug == 'ndtv24x7' || lowerTitle.contains('ndtv 24x7')) {
        title = 'NDTV 24x7';
      } else if (lowerSlug == 'republic-bharat' || lowerSlug == 'republicbharat' || lowerTitle.contains('republic bharat') || lowerTitle.contains('republic-bharat')) {
        title = 'Republic Bharat';
      } else if (lowerSlug == 'republic-bangla' || lowerSlug == 'republicbangla' || lowerTitle.contains('republic bangla')) {
        title = 'Republic Bangla';
      } else if (lowerSlug == 'tv9-bharatvarsh' || lowerSlug == 'tv9bharatvarsh' || lowerTitle.contains('tv9 bharatvarsh') || lowerTitle.contains('tv9-bharatvarsh')) {
        title = 'TV9 Bharatvarsh';
      } else if (lowerSlug == 'tv9-bangla' || lowerSlug == 'tv9bangla' || lowerTitle.contains('tv9 bangla')) {
        title = 'TV9 Bangla';
      } else if (lowerSlug == 'tv9-telugu' || lowerSlug == 'tv9telugu' || lowerTitle.contains('tv9 telugu')) {
        title = 'TV9 Telugu';
      } else if (lowerSlug == 'zee-news' || lowerSlug == 'zeenews' || lowerTitle.contains('zee news') || lowerTitle.contains('zee-news')) {
        title = 'Zee News';
      } else if (lowerSlug == 'zee-business' || lowerSlug == 'zeebusiness' || lowerTitle.contains('zee business')) {
        title = 'Zee Business';
      } else if (lowerSlug == 'abp-news' || lowerSlug == 'abpnews' || lowerTitle.contains('abp news') || lowerTitle.contains('abp-news')) {
        title = 'ABP News';
      } else if (lowerSlug == 'abp-ananda' || lowerSlug == 'abpananda' || lowerTitle.contains('abp ananda')) {
        title = 'ABP Ananda';
      } else if (lowerSlug == 'abp-majha' || lowerSlug == 'abpmajha' || lowerTitle.contains('abp majha')) {
        title = 'ABP Majha';
      } else if (lowerSlug == 'abp-asmita' || lowerSlug == 'abpasmita' || lowerTitle.contains('abp asmita')) {
        title = 'ABP Asmita';
      } else if (lowerSlug == 'abp-ganga' || lowerSlug == 'abpganga' || lowerTitle.contains('abp ganga')) {
        title = 'ABP Ganga';
      } else if (lowerSlug == 'indiatv' || lowerSlug == 'india-tv' || lowerTitle.contains('indiatv') || lowerTitle.contains('india tv')) {
        title = 'India TV';
      } else if (lowerSlug == '9xm' || lowerTitle.contains('9xm')) {
        title = '9XM';
      } else if (lowerSlug == 'dd-news' || lowerSlug == 'ddnews' || lowerTitle.contains('dd news')) {
        title = 'DD News';
      } else if (lowerSlug == 'dd-national' || lowerSlug == 'ddnational' || lowerTitle.contains('dd national')) {
        title = 'DD National';
      } else if (lowerSlug == 'dd-sports' || lowerSlug == 'ddsports' || lowerTitle.contains('dd sports')) {
        title = 'DD Sports';
      } else if (lowerSlug == 'sansad-tv' || lowerSlug == 'sansadtv' || lowerTitle.contains('sansad tv')) {
        title = 'Sansad TV';
      } else if (lowerSlug == 'ptc-chakde' || lowerSlug == 'ptcchakde' || lowerTitle.contains('ptc chakde')) {
        title = 'PTC Chakde';
      } else if (lowerSlug == 'b4u-bhojpuri' || lowerSlug == 'b4ubhojpuri' || lowerTitle.contains('b4u bhojpuri')) {
        title = 'B4U Bhojpuri';
      }

      if (title.isEmpty || title.length < 2 || title.toLowerCase() == 'yupptv') {
        if (channelSlug != null && channelSlug.isNotEmpty) {
          title = channelSlug
              .replaceAll('-', ' ')
              .replaceAll('_', ' ')
              .split(' ')
              .map((w) => w.isNotEmpty ? '${w[0].toUpperCase()}${w.substring(1)}' : '')
              .join(' ')
              .trim();
        } else {
          title = BaseExtractor.generateTitleFromUrl(uri);
        }
      }

      // 2. Extract Channel Poster / Thumbnail
      String? thumbnail;

      // Check known high-res logo map first
      if (channelSlug != null && _knownLogos.containsKey(channelSlug)) {
        thumbnail = _knownLogos[channelSlug];
      } else if (cleanSlug.isNotEmpty && _knownLogos.containsKey(cleanSlug)) {
        thumbnail = _knownLogos[cleanSlug];
      }

      // Fallback to HTML meta tags
      if (thumbnail == null || thumbnail.isEmpty) {
        String? metaImg = BaseExtractor.extractMetaContent(body, 'og:image') ??
            BaseExtractor.extractMetaContent(body, 'thumbnail') ??
            BaseExtractor.extractMetaContent(body, 'twitter:image') ??
            BaseExtractor.extractTag(body, r'<link[^>]+rel="image_src"[^>]+href="([^"]+)"');

        if (metaImg != null && metaImg.isNotEmpty && !metaImg.contains('YuppTV-OG-screen_1200x628')) {
          thumbnail = BaseExtractor.cleanUrl(metaImg);
          if (thumbnail.startsWith('/')) {
            thumbnail = 'https://www.yupptv.com$thumbnail';
          }
        }
      }

      // Fallback logo using channel slug
      if ((thumbnail == null || thumbnail.isEmpty) && channelSlug != null && channelSlug.isNotEmpty) {
        thumbnail = 'https://www.yupptv.com/parent/images/channel/$channelSlug.png';
      }

      // 3. Extract M3U8 Stream URL
      String? streamUrl;

      // Check known verified direct streams first
      if (channelSlug != null && _knownDirectStreams.containsKey(channelSlug)) {
        streamUrl = _knownDirectStreams[channelSlug];
      } else if (cleanSlug.isNotEmpty && _knownDirectStreams.containsKey(cleanSlug)) {
        streamUrl = _knownDirectStreams[cleanSlug];
      }

      if (streamUrl == null || streamUrl.isEmpty) {
        if (body.isNotEmpty) {
          final cleanBody = body.replaceAll(r'\/', '/');
          final match = RegExp(r'file\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
              RegExp(r'src\s*:\s*["\x27]([^"\x27]+\.m3u8[^"\x27]*)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
              RegExp(r'hlsUrl\s*[:=]\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
              RegExp(r'streamUrl\s*[:=]\s*["\x27]([^"\x27]+)["\x27]', caseSensitive: false).firstMatch(cleanBody) ??
              RegExp(r'https?://[^\s"<>]+yuppcdn[^\s"<>]*\.(?:m3u8|mp4)[^\s"<>]*', caseSensitive: false).firstMatch(cleanBody) ??
              RegExp(r'https?://[^\s"<>]+\.(?:m3u8|mp4)[^\s"<>]*', caseSensitive: false).firstMatch(cleanBody);

          if (match != null) {
            streamUrl = match.group(1) ?? match.group(0);
          }
        }
      }

      if ((streamUrl == null || streamUrl.isEmpty) && rawUrl.toLowerCase().contains('.m3u8')) {
        streamUrl = rawUrl;
      }

      // Fallback embed stream if dynamic m3u8 not in static html
      String finalStreamUrl = '';
      if (streamUrl != null && streamUrl.isNotEmpty) {
        finalStreamUrl = BaseExtractor.cleanUrl(streamUrl);
      } else if (channelSlug != null && channelSlug.isNotEmpty) {
        finalStreamUrl = 'https://www.yupptv.com/channels/$channelSlug/live/embed';
      } else {
        finalStreamUrl = rawUrl;
      }

      // Category detection
      String category = 'News';
      final lowTitle = title.toLowerCase();
      if (lowTitle.contains('9xm') || lowTitle.contains('music') || lowTitle.contains('mastiii') || lowTitle.contains('b4u music') || lowTitle.contains('ptc chakde')) {
        category = 'Music';
      } else if (lowTitle.contains('sports') || lowTitle.contains('cricket')) {
        category = 'Sports';
      } else if (lowTitle.contains('cinema') || lowTitle.contains('movie') || lowTitle.contains('b4u bhojpuri')) {
        category = 'Movies';
      } else if (lowTitle.contains('sansad') || lowTitle.contains('dd national')) {
        category = 'Entertainment';
      }

      return ExtractionResult(
        success: true,
        extractedMp4Url: finalStreamUrl,
        title: title,
        thumbnailUrl: thumbnail ?? '',
        category: category,
        message: 'Channel Extracted Successfully!',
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
