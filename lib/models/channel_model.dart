class ChannelModel {
  final String name;
  final String logoUrl;
  final String streamUrl;
  final String country;
  final String groupTitle;
  final String tvgId;
  final String language;
  final String quality;
  final bool isYouTube;
  final bool isTwitch;
  final String? originalUrl;

  const ChannelModel({
    required this.name,
    required this.logoUrl,
    required this.streamUrl,
    required this.country,
    required this.groupTitle,
    required this.tvgId,
    required this.language,
    required this.quality,
    this.isYouTube = false,
    this.isTwitch = false,
    this.originalUrl,
  });

  /// Infer channel genre/category based on actual content delivery
  String get genre {
    final clean = '$name $groupTitle'.toLowerCase();
    
    // 1. News
    if (clean.contains('news') || 
        clean.contains('aaj tak') || 
        clean.contains('abp') || 
        clean.contains('ndtv') || 
        clean.contains('zee 24') || 
        clean.contains('taas') || 
        clean.contains('business') || 
        clean.contains('cna') || 
        clean.contains('bloomberg') ||
        clean.contains('cnn') || 
        clean.contains('bbc') || 
        clean.contains('dw') || 
        clean.contains('france 24') || 
        clean.contains('aljazeera') || 
        clean.contains('samachar') ||
        clean.contains('khabar') ||
        clean.contains('bulletin') ||
        clean.contains('media')) {
      return 'News';
    }

    // 2. Music
    if (clean.contains('music') || 
        clean.contains('mastiii') || 
        clean.contains('9xm') || 
        clean.contains('jalwa') || 
        clean.contains('tashan') || 
        clean.contains('jhakaas') || 
        clean.contains('b4u music') || 
        clean.contains('singing') || 
        clean.contains('7s') ||
        clean.contains('song') || 
        clean.contains('beats')) {
      return 'Music';
    }

    // 3. Movies
    if (clean.contains('cinema') || 
        clean.contains('movie') || 
        clean.contains('film') || 
        clean.contains('b4u movies') || 
        clean.contains('boxoffice') || 
        clean.contains('action') ||
        clean.contains('blockbuster')) {
      return 'Movies';
    }

    // 4. Sports
    if (clean.contains('sports') || 
        clean.contains('sport') || 
        clean.contains('cricket') || 
        clean.contains('football') || 
        clean.contains('dd sports') ||
        clean.contains('racing') || 
        clean.contains('golf')) {
      return 'Sports';
    }

    // 5. Devotional / Religious
    if (clean.contains('aastha') || 
        clean.contains('sanskar') || 
        clean.contains('religious') || 
        clean.contains('bhakti') || 
        clean.contains('devotional') || 
        clean.contains('peace tv') || 
        clean.contains('god') ||
        clean.contains('prayer') || 
        clean.contains('church') || 
        clean.contains('quran') || 
        clean.contains('satsang') || 
        clean.contains('pravachan')) {
      return 'Religious';
    }

    // 6. Documentary & Learning
    if (clean.contains('documentary') || 
        clean.contains('history') || 
        clean.contains('science') || 
        clean.contains('nature') || 
        clean.contains('discovery') || 
        clean.contains('geographic') || 
        clean.contains('learning') ||
        clean.contains('education') || 
        clean.contains('space') || 
        clean.contains('nasa') || 
        clean.contains('wild')) {
      return 'Documentary';
    }

    // 7. Kids
    if (clean.contains('kids') || 
        clean.contains('cartoon') || 
        clean.contains('disney') || 
        clean.contains('nickelodeon') || 
        clean.contains('pogo') ||
        clean.contains('anime') || 
        clean.contains('animation')) {
      return 'Kids';
    }

    // 8. Entertainment
    if (clean.contains('entertainment') || 
        clean.contains('tv') || 
        clean.contains('television') || 
        clean.contains('national') || 
        clean.contains('zee bangla') || 
        clean.contains('serial') || 
        clean.contains('drama') || 
        clean.contains('show') || 
        clean.contains('comedy')) {
      return 'Entertainment';
    }

    return 'General';
  }

  static bool _isYouTubeUrl(String url) {
    final l = url.toLowerCase();
    return l.contains('youtube.com') || l.contains('youtu.be');
  }

  static bool _isTwitchUrl(String url) {
    return url.toLowerCase().contains('twitch.tv');
  }

  /// Infer channel broadcast language
  static String inferLanguage(String name, String group, String country) {
    final clean = '$name $group'.toLowerCase();

    if (clean.contains('bangla') || clean.contains('bengali') || clean.contains('aamar') || clean.contains('sonar') || clean.contains('jamuna') || clean.contains('somoy') || clean.contains('independent')) return 'Bengali';
    if (clean.contains('taas') || clean.contains('marathi') || clean.contains('majha') || clean.contains('saam')) return 'Marathi';
    if (clean.contains('gujarati') || clean.contains('gujarat') || clean.contains('vtv')) return 'Gujarati';
    if (clean.contains('tamil') || clean.contains('sun tv') || clean.contains('polimer') || clean.contains('thanthi') || clean.contains('puthiya')) return 'Tamil';
    if (clean.contains('kannada') || clean.contains('suvarna') || clean.contains('public tv')) return 'Kannada';
    if (clean.contains('telugu') || clean.contains('etv') || clean.contains('sakshi') || clean.contains('tnews')) return 'Telugu';
    if (clean.contains('malayalam') || clean.contains('asianet') || clean.contains('manorama') || clean.contains('kairali')) return 'Malayalam';
    if (clean.contains('punjabi') || clean.contains('tashan') || clean.contains('ptc') || clean.contains('mh1')) return 'Punjabi';
    if (clean.contains('urdu') || clean.contains('hum') || clean.contains('ary') || clean.contains('geo')) return 'Urdu';

    final countryUpper = country.toUpperCase();
    if (countryUpper == 'US' || countryUpper == 'GB' || countryUpper == 'UK' || countryUpper == 'CA' || countryUpper == 'SG' || countryUpper == 'AU') return 'English';
    if (countryUpper == 'JP') return 'Japanese';
    if (countryUpper == 'KR') return 'Korean';
    if (countryUpper == 'DE') return 'German';
    if (countryUpper == 'FR') return 'French';

    if (clean.contains('bbc') || clean.contains('cnn') || clean.contains('al jazeera') || clean.contains('dw') || clean.contains('france 24') || clean.contains('bloomberg') || clean.contains('euronews') || clean.contains('nhk') || clean.contains('cna') || clean.contains('ndtv') || clean.contains('international') || clean.contains('eng')) return 'English';

    if (countryUpper == 'IN' || countryUpper == 'INDIA' || clean.contains('india') || clean.contains('aaj tak') || clean.contains('abp') || clean.contains('zee') || clean.contains('star') || clean.contains('colors') || clean.contains('dd ') || clean.contains('9x') || clean.contains('sanskar') || clean.contains('aastha')) return 'Hindi';

    return 'English';
  }

  static String _normalizeLanguageCode(String code) {
    final clean = code.trim().toLowerCase();
    if (clean == 'en' || clean.contains('english')) return 'English';
    if (clean == 'hi' || clean.contains('hindi')) return 'Hindi';
    if (clean == 'bn' || clean.contains('bengali') || clean.contains('bangla')) return 'Bengali';
    if (clean == 'ta' || clean.contains('tamil')) return 'Tamil';
    if (clean == 'te' || clean.contains('telugu')) return 'Telugu';
    if (clean == 'kn' || clean.contains('kannada')) return 'Kannada';
    if (clean == 'ml' || clean.contains('malayalam')) return 'Malayalam';
    if (clean == 'mr' || clean.contains('marathi')) return 'Marathi';
    if (clean == 'gu' || clean.contains('gujarati')) return 'Gujarati';
    if (clean == 'pa' || clean.contains('punjabi')) return 'Punjabi';
    if (clean == 'ur' || clean.contains('urdu')) return 'Urdu';
    if (clean == 'ja' || clean.contains('japanese') || clean == 'jp') return 'Japanese';
    if (clean == 'ko' || clean.contains('korean') || clean == 'kr') return 'Korean';
    if (clean == 'fr' || clean.contains('french')) return 'French';
    if (clean == 'de' || clean.contains('german')) return 'German';

    if (code.isNotEmpty) {
      return code[0].toUpperCase() + code.substring(1);
    }
    return code;
  }

  /// Infer channel video streaming quality resolution
  static String inferQuality(String name, String url) {
    final clean = '$name $url'.toLowerCase();

    if (clean.contains('4k') || clean.contains('2160p')) return '4K Ultra';
    if (clean.contains('1080p') || clean.contains('fhd') || clean.contains('fullhd')) return '1080p FHD';
    if (clean.contains('720p') || clean.contains('hd')) return '720p HD';
    if (clean.contains('576p') || clean.contains('480p') || clean.contains('sd')) return '576p SD';

    return '1080p FHD';
  }

  /// High-precision verified real TV Channel Logo resolver with Wikimedia & IPTV CDN
  static String resolveLogoUrl(String name, String rawLogo, {String tvgId = ''}) {
    if (rawLogo.isNotEmpty &&
        rawLogo.startsWith('http') &&
        !rawLogo.contains('ui-avatars.com')) {
      return rawLogo;
    }

    final clean = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

    final Map<String, String> realLogoMap = {
      'aajtak': 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/28/Aaj_Tak_logo.svg/320px-Aaj_Tak_logo.svg.png',
      'abpnews': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/52/ABP_News_logo.png/320px-ABP_News_logo.png',
      'abp': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/52/ABP_News_logo.png/320px-ABP_News_logo.png',
      'ndtv': 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/25/NDTV_logo.svg/320px-NDTV_logo.svg.png',
      'republic': 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c9/Republic_TV_logo.png/320px-Republic_TV_logo.png',
      'news18': 'https://upload.wikimedia.org/wikipedia/commons/thumb/3/30/News18_logo.svg/320px-News18_logo.svg.png',
      'tv9': 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/90/TV9_Kannada_logo.png/320px-TV9_Kannada_logo.png',
      'zeenews': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Zee_News_logo.svg/320px-Zee_News_logo.svg.png',
      'zeebangla': 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e0/Zee_Bangla_Logo.png/320px-Zee_Bangla_Logo.png',
      'zeebusiness': 'https://upload.wikimedia.org/wikipedia/commons/thumb/3/32/Zee_Business.png/320px-Zee_Business.png',
      'zeecinema': 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/00/Zee_Cinema_logo.png/320px-Zee_Cinema_logo.png',
      'zee24': 'https://upload.wikimedia.org/wikipedia/commons/thumb/3/30/Zee_24_Taas.png/320px-Zee_24_Taas.png',
      'zee': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Zee_News_logo.svg/320px-Zee_News_logo.svg.png',
      '9xm': 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0e/9XM_Logo.png/320px-9XM_Logo.png',
      '9xjalwa': 'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d7/9X_Jalwa_logo.png/320px-9X_Jalwa_logo.png',
      '9xjhakaas': 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e8/9X_Jhakaas_logo.png/320px-9X_Jhakaas_logo.png',
      '9xtashan': 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/7b/9X_Tashan_logo.png/320px-9X_Tashan_logo.png',
      '10tv': 'https://upload.wikimedia.org/wikipedia/commons/thumb/b/b3/10TV_Telugu_logo.png/320px-10TV_Telugu_logo.png',
      'ddnews': 'https://upload.wikimedia.org/wikipedia/commons/thumb/d/d6/DD_News_Logo.png/320px-DD_News_Logo.png',
      'ddnational': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/52/DD_National_logo.png/320px-DD_National_logo.png',
      'ddsports': 'https://upload.wikimedia.org/wikipedia/commons/thumb/1/14/DD_Sports_Logo.png/320px-DD_Sports_Logo.png',
      'ddbharati': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/52/DD_National_logo.png/320px-DD_National_logo.png',
      'aastha': 'https://raw.githubusercontent.com/iptv-org/epg/master/logos/AasthaTV.in.png',
      'sanskar': 'https://raw.githubusercontent.com/iptv-org/epg/master/logos/SanskarTV.in.png',
      'mastiii': 'https://raw.githubusercontent.com/iptv-org/epg/master/logos/Mastiii.in.png',
      'b4u': 'https://raw.githubusercontent.com/iptv-org/epg/master/logos/B4UMusic.in.png',
      'starplus': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/6f/Star_Plus_logo_2018.png/320px-Star_Plus_logo_2018.png',
      'starsports': 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/91/Star_Sports_logo.svg/320px-Star_Sports_logo.svg.png',
      'sony': 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/ca/Sony_Entertainment_Television_logo.svg/320px-Sony_Entertainment_Television_logo.svg.png',
      'colors': 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/87/Colors_TV_logo.png/320px-Colors_TV_logo.png',
      'bbc': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/62/BBC_News_2019.svg/320px-BBC_News_2019.svg.png',
      'cnn': 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/66/CNN_International_logo.svg/320px-CNN_International_logo.svg.png',
      'aljazeera': 'https://upload.wikimedia.org/wikipedia/en/thumb/f/f2/Al_Jazeera_English_Logo.svg/320px-Al_Jazeera_English_Logo.svg.png',
      'dw': 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/75/Deutsche_Welle_logo.svg/320px-Deutsche_Welle_logo.svg.png',
      'france24': 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a4/France_24_logo.svg/320px-France_24_logo.svg.png',
      'bloomberg': 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/57/Bloomberg_Television_logo.svg/320px-Bloomberg_Television_logo.svg.png',
    };

    for (final entry in realLogoMap.entries) {
      if (clean.contains(entry.key)) {
        return entry.value;
      }
    }

    if (tvgId.isNotEmpty) {
      final cleanId = tvgId.split('@').first.trim();
      if (cleanId.isNotEmpty) {
        return 'https://raw.githubusercontent.com/iptv-org/epg/master/logos/$cleanId.png';
      }
    }

    return 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(name)}&background=1E293B&color=38BDF8&size=200&bold=true';
  }

  factory ChannelModel.fromM3uEntry({
    required String extinfLine,
    required String streamUrl,
    String defaultGroup = '',
    String defaultCountry = '',
  }) {
    String name = '';
    String logoUrl = '';
    String country = '';
    String groupTitle = defaultGroup;
    String tvgId = '';

    final tvgNameMatch = RegExp(r'tvg-name="([^"]*)"').firstMatch(extinfLine);
    if (tvgNameMatch != null) name = tvgNameMatch.group(1) ?? '';

    final tvgLogoMatch = RegExp(r'tvg-logo="([^"]*)"').firstMatch(extinfLine);
    if (tvgLogoMatch != null) logoUrl = tvgLogoMatch.group(1) ?? '';

    final countryMatch = RegExp(r'tvg-country="([^"]*)"').firstMatch(extinfLine);
    if (countryMatch != null) country = countryMatch.group(1) ?? '';

    final groupMatch = RegExp(r'group-title="([^"]*)"').firstMatch(extinfLine);
    if (groupMatch != null && (groupMatch.group(1) ?? '').isNotEmpty) {
      groupTitle = groupMatch.group(1)!;
    }

    final tvgIdMatch = RegExp(r'tvg-id="([^"]*)"').firstMatch(extinfLine);
    if (tvgIdMatch != null) tvgId = tvgIdMatch.group(1) ?? '';

    if (name.isEmpty && tvgId.isNotEmpty) {
      name = tvgId.split('.').first.split('@').first;
      name = name.replaceAllMapped(RegExp(r'([a-z])([A-Z])'), (m) => '${m[1]} ${m[2]}');
    }

    if (name.isEmpty) {
      final commaIdx = extinfLine.lastIndexOf(',');
      if (commaIdx != -1 && commaIdx < extinfLine.length - 1) {
        name = extinfLine.substring(commaIdx + 1).trim();
      }
    }

    String language = '';
    final langMatch = RegExp(r'(?:tvg-language|language|tvg-lang)="([^"]*)"').firstMatch(extinfLine);
    if (langMatch != null) language = langMatch.group(1) ?? '';

    if (country.isEmpty) {
      if (defaultCountry.isNotEmpty) {
        country = defaultCountry;
      } else if (groupTitle == 'India' || defaultGroup == 'India') {
        country = 'IN';
      }
    }

    final finalName = name.isEmpty ? 'Live Channel' : name;
    final finalGroup = groupTitle.isEmpty ? 'Other' : groupTitle;
    final finalLanguage = language.isNotEmpty
        ? _normalizeLanguageCode(language)
        : inferLanguage(finalName, finalGroup, country);

    return ChannelModel(
      name: finalName,
      logoUrl: resolveLogoUrl(finalName, logoUrl, tvgId: tvgId),
      streamUrl: streamUrl.trim(),
      country: country,
      groupTitle: finalGroup,
      tvgId: tvgId,
      language: finalLanguage,
      quality: inferQuality(finalName, streamUrl),
      isYouTube: _isYouTubeUrl(streamUrl),
      isTwitch: _isTwitchUrl(streamUrl),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'logoUrl': logoUrl,
      'streamUrl': streamUrl,
      'country': country,
      'groupTitle': groupTitle,
      'tvgId': tvgId,
      'language': language,
      'quality': quality,
      'isYouTube': isYouTube,
      'isTwitch': isTwitch,
      'originalUrl': originalUrl,
    };
  }

  factory ChannelModel.fromJson(Map<String, dynamic> json) {
    return ChannelModel(
      name: json['name'] ?? 'Live Channel',
      logoUrl: json['logoUrl'] ?? '',
      streamUrl: json['streamUrl'] ?? '',
      country: json['country'] ?? 'IN',
      groupTitle: json['groupTitle'] ?? 'General',
      tvgId: json['tvgId'] ?? '',
      language: json['language'] ?? 'Hindi',
      quality: json['quality'] ?? 'Auto',
      isYouTube: json['isYouTube'] ?? false,
      isTwitch: json['isTwitch'] ?? false,
      originalUrl: json['originalUrl'],
    );
  }

  ChannelModel copyWith({
    String? name,
    String? logoUrl,
    String? streamUrl,
    String? country,
    String? groupTitle,
    String? tvgId,
    String? language,
    String? quality,
    bool? isYouTube,
    bool? isTwitch,
    String? originalUrl,
  }) {
    return ChannelModel(
      name: name ?? this.name,
      logoUrl: logoUrl ?? this.logoUrl,
      streamUrl: streamUrl ?? this.streamUrl,
      country: country ?? this.country,
      groupTitle: groupTitle ?? this.groupTitle,
      tvgId: tvgId ?? this.tvgId,
      language: language ?? this.language,
      quality: quality ?? this.quality,
      isYouTube: isYouTube ?? this.isYouTube,
      isTwitch: isTwitch ?? this.isTwitch,
      originalUrl: originalUrl ?? this.originalUrl,
    );
  }
}
