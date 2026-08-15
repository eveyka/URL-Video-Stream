import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/channel_model.dart';
import '../utils/constants.dart';

class IptvService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;



  // Free-TV IPTV Live Master Playlist (updated continuously on GitHub)
  static const String freeTvMasterPlaylistUrl =
      'https://raw.githubusercontent.com/Free-TV/IPTV/master/playlist.m3u8';

  // Country M3U Playlist Mapping for 9 Countries
  static const Map<String, Map<String, String>> _countryPlaylistMap = {
    'IN': {'name': 'India', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/in.m3u'},
    'US': {'name': 'USA', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/us.m3u'},
    'GB': {'name': 'UK', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/uk.m3u'},
    'JP': {'name': 'Japan', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/jp.m3u'},
    'DE': {'name': 'Germany', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/de.m3u'},
    'SG': {'name': 'Singapore', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/sg.m3u'},
    'CA': {'name': 'Canada', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/ca.m3u'},
    'FR': {'name': 'France', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/fr.m3u'},
    'KR': {'name': 'South Korea', 'url': 'https://raw.githubusercontent.com/iptv-org/iptv/master/streams/kr.m3u'},
  };

  // In-Memory Cache for Instant Zero-Delay Load
  static List<ChannelModel>? _cachedChannels;

  // Set of verified dead/expired stream URLs
  static final Set<String> _deadStreamUrls = {};
  static const String _deadUrlsPrefsKey = 'iptv_dead_stream_urls';
  static bool _hasLoadedDeadUrls = false;

  /// Load dead stream URLs from SharedPreferences
  static Future<void> loadDeadUrls() async {
    if (_hasLoadedDeadUrls) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = prefs.getStringList(_deadUrlsPrefsKey);
      if (list != null) {
        _deadStreamUrls.addAll(list);
      }
      _hasLoadedDeadUrls = true;
    } catch (_) {}
  }

  /// Mark a stream URL as dead permanently
  static Future<void> markUrlAsDead(String streamUrl) async {
    if (_deadStreamUrls.contains(streamUrl)) return;
    _deadStreamUrls.add(streamUrl);
    _cachedChannels?.removeWhere((ch) => ch.streamUrl == streamUrl);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_deadUrlsPrefsKey, _deadStreamUrls.toList());
    } catch (_) {}
  }

  /// Returns proxied stream URL via Cloudflare Worker to bypass ISP blocks / CORS restrictions
  static String getProxiedStreamUrl(ChannelModel channel) {
    if (channel.streamUrl.startsWith('http') &&
        !channel.streamUrl.contains('workers.dev') &&
        AppConstants.cloudflareWorkerUrl.isNotEmpty) {
      return '${AppConstants.cloudflareWorkerUrl}/proxy?url=${Uri.encodeComponent(channel.streamUrl)}';
    }
    return channel.streamUrl;
  }

  /// Check if the user has active internet connection
  static Future<bool> checkInternet() async {
    try {
      final response = await http.get(Uri.parse('https://www.google.com')).timeout(const Duration(seconds: 3));
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  /// Verifies a stream URL's availability using HEAD and GET request with low bandwidth
  static Future<bool> verifyStreamUrl(ChannelModel channel) async {
    if (channel.isYouTube) {
      return true; // YouTube links are highly stable, don't ping
    }

    // Try direct link first
    bool directWorks = await _pingUrl(channel.streamUrl);
    if (directWorks) return true;

    // Try proxied stream url if not from India or if direct failed
    final proxiedUrl = getProxiedStreamUrl(channel);
    if (proxiedUrl != channel.streamUrl) {
      bool proxiedWorks = await _pingUrl(proxiedUrl);
      if (proxiedWorks) return true;
    }

    return false;
  }

  static Future<bool> _pingUrl(String url) async {
    // 1. Try HEAD request
    try {
      final response = await http.head(
        Uri.parse(url),
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
        },
      ).timeout(const Duration(milliseconds: 1600));

      if (response.statusCode >= 200 && response.statusCode < 400) {
        return true;
      }
    } catch (_) {}

    // 2. Try GET request with byte Range header (low bandwidth)
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36',
          'Range': 'bytes=0-100',
        },
      ).timeout(const Duration(milliseconds: 1600));

      if (response.statusCode >= 200 && response.statusCode < 400) {
        return true;
      }
    } catch (_) {}

    return false;
  }

  static const String _keyAdminChannels = 'iptv_admin_custom_channels';

  static String _channelDocId(ChannelModel c) =>
      Uri.encodeComponent(c.name.isNotEmpty ? c.name : c.streamUrl)
          .replaceAll('%', '_')
          .replaceAll('.', '_');

  /// Real-time stream of custom channels added by admin from Firestore
  static Stream<List<ChannelModel>> getCustomChannelsStream() {
    return _db.collection('custom_channels').snapshots().map((snap) {
      return snap.docs.map((d) => ChannelModel.fromJson(d.data())).toList();
    });
  }

  /// Load custom admin added channels from Firestore (with SharedPreferences fallback)
  static Future<List<ChannelModel>> loadCustomChannels() async {
    // 1. Try loading from Firestore first
    try {
      final snap = await _db.collection('custom_channels').get();
      if (snap.docs.isNotEmpty) {
        final firestoreList = snap.docs.map((d) {
          final data = d.data();
          return ChannelModel.fromJson(data);
        }).toList();

        // Update local SharedPreferences cache
        final prefs = await SharedPreferences.getInstance();
        final encoded = jsonEncode(firestoreList.map((c) => c.toJson()).toList());
        await prefs.setString(_keyAdminChannels, encoded);

        return firestoreList;
      }
    } catch (e) {
      debugPrint('loadCustomChannels from Firestore error: $e');
    }

    // 2. Fallback to local SharedPreferences cache if offline or Firestore empty
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonString = prefs.getString(_keyAdminChannels);
      if (jsonString != null && jsonString.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(jsonString);
        return decoded.map((e) => ChannelModel.fromJson(e as Map<String, dynamic>)).toList();
      }
    } catch (_) {}
    return [];
  }

  /// Add new custom admin channel to Firestore and local cache
  static Future<void> saveCustomChannel(ChannelModel channel) async {
    try {
      // 1. Save to SharedPreferences & memory cache
      final list = await loadCustomChannels();
      list.removeWhere((c) =>
          c.name.toLowerCase() == channel.name.toLowerCase() ||
          c.streamUrl == channel.streamUrl);
      list.insert(0, channel);

      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map((c) => c.toJson()).toList());
      await prefs.setString(_keyAdminChannels, encoded);

      if (_cachedChannels != null) {
        _cachedChannels!.removeWhere((c) =>
            c.name.toLowerCase() == channel.name.toLowerCase() ||
            c.streamUrl == channel.streamUrl);
        _cachedChannels!.insert(0, channel);
      }

      // 2. Save to Firestore custom_channels collection
      await _db.collection('custom_channels').doc(_channelDocId(channel)).set(
        channel.toJson(),
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('saveCustomChannel error: $e');
    }
  }

  /// Delete a channel permanently from Firestore and local storage
  static Future<void> deleteCustomChannel(ChannelModel channel) async {
    try {
      // 1. Remove from local SharedPreferences cache & memory cache
      final list = await loadCustomChannels();
      list.removeWhere((c) =>
          c.name.toLowerCase() == channel.name.toLowerCase() ||
          c.streamUrl == channel.streamUrl);

      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(list.map((c) => c.toJson()).toList());
      await prefs.setString(_keyAdminChannels, encoded);

      if (_cachedChannels != null) {
        _cachedChannels!.removeWhere((c) =>
            c.name.toLowerCase() == channel.name.toLowerCase() ||
            c.streamUrl == channel.streamUrl);
      }

      // Also add streamUrl to dead stream URLs set to prevent reload
      _deadStreamUrls.add(channel.streamUrl);
      await prefs.setStringList(_deadUrlsPrefsKey, _deadStreamUrls.toList());

      // 2. Delete document from Firestore custom_channels collection
      await _db.collection('custom_channels').doc(_channelDocId(channel)).delete();
    } catch (e) {
      debugPrint('deleteCustomChannel error: $e');
    }
  }


  static const String _keyCustomLogos = 'iptv_custom_channel_logos';

  /// Update any channel (custom or default) globally in Firestore & local storage
  static Future<void> updateChannelGlobally({
    required String originalName,
    required ChannelModel updatedChannel,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // 1. Save custom logo override if logoUrl changed
      if (updatedChannel.logoUrl.isNotEmpty) {
        final logosJson = prefs.getString(_keyCustomLogos);
        Map<String, String> logos = {};
        if (logosJson != null && logosJson.isNotEmpty) {
          final decoded = jsonDecode(logosJson) as Map<String, dynamic>;
          logos = decoded.map((k, v) => MapEntry(k, v.toString()));
        }
        logos[originalName] = updatedChannel.logoUrl;
        logos[updatedChannel.name] = updatedChannel.logoUrl;
        await prefs.setString(_keyCustomLogos, jsonEncode(logos));

        // Save logo override to Firestore custom_logos doc
        await _db.collection('app_config').doc('custom_channel_logos').set({
          originalName: updatedChannel.logoUrl,
          updatedChannel.name: updatedChannel.logoUrl,
        }, SetOptions(merge: true));
      }

      // 2. Update custom admin channels list
      final customList = await loadCustomChannels();
      final idx = customList.indexWhere((c) =>
          c.name.toLowerCase() == originalName.toLowerCase() ||
          c.name.toLowerCase() == updatedChannel.name.toLowerCase() ||
          c.streamUrl == updatedChannel.streamUrl);

      if (idx != -1) {
        customList[idx] = updatedChannel;
      } else {
        customList.insert(0, updatedChannel);
      }
      final encoded = jsonEncode(customList.map((c) => c.toJson()).toList());
      await prefs.setString(_keyAdminChannels, encoded);

      // 3. Save to Firestore
      await _db.collection('custom_channels').doc(_channelDocId(updatedChannel)).set(
        updatedChannel.toJson(),
        SetOptions(merge: true),
      );

      // 4. Update memory cache immediately
      if (_cachedChannels != null) {
        final cacheIdx = _cachedChannels!.indexWhere((c) =>
            c.name.toLowerCase() == originalName.toLowerCase() ||
            c.name.toLowerCase() == updatedChannel.name.toLowerCase() ||
            c.streamUrl == updatedChannel.streamUrl);
        if (cacheIdx != -1) {
          _cachedChannels![cacheIdx] = updatedChannel;
        } else {
          _cachedChannels!.insert(0, updatedChannel);
        }
      }
    } catch (e) {
      debugPrint('updateChannelGlobally error: $e');
    }
  }

  /// Sync user pinned channels (Live TV & Home) to Firestore under users/{userId}
  static Future<void> syncPinnedChannelsToFirestore({
    required String userId,
    List<String>? pinnedTvChannels,
    List<String>? pinnedHomeChannels,
  }) async {
    if (userId.isEmpty) return;
    try {
      final Map<String, dynamic> data = {};
      if (pinnedTvChannels != null) {
        data['pinnedTvChannels'] = pinnedTvChannels;
      }
      if (pinnedHomeChannels != null) {
        data['pinnedHomeChannels'] = pinnedHomeChannels;
      }
      if (data.isNotEmpty) {
        await _db.collection('users').doc(userId).set(data, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('syncPinnedChannelsToFirestore error: $e');
    }
  }

  /// Load user pinned channels from Firestore
  static Future<Map<String, List<String>>> loadPinnedChannelsFromFirestore(String userId) async {
    if (userId.isEmpty) return {};
    try {
      final doc = await _db.collection('users').doc(userId).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        final tv = (data['pinnedTvChannels'] as List?)?.map((e) => e.toString()).toList();
        final home = (data['pinnedHomeChannels'] as List?)?.map((e) => e.toString()).toList();
        return {
          if (tv != null) 'pinnedTvChannels': tv,
          if (home != null) 'pinnedHomeChannels': home,
        };
      }
    } catch (e) {
      debugPrint('loadPinnedChannelsFromFirestore error: $e');
    }
    return {};
  }

  /// Check if a channel is an Indian channel
  static bool isIndianChannel(ChannelModel c) {
    final country = c.country.toUpperCase();
    final group = c.groupTitle.toLowerCase();
    final name = c.name.toLowerCase();
    final tvgId = c.tvgId.toLowerCase();

    if (country == 'IN' || country == 'INDIA' || group == 'india' || group.contains('india')) {
      return true;
    }
    if (tvgId.endsWith('.in') || tvgId.contains('.in@') || tvgId.contains('.in')) {
      return true;
    }
    if (name.contains('aaj tak') ||
        name.contains('abp') ||
        name.contains('ndtv') ||
        name.contains('zee') ||
        name.contains('star plus') ||
        name.contains('star sports') ||
        name.contains('colors') ||
        name.contains('sony') ||
        name.contains('dd ') ||
        name.contains('dd news') ||
        name.contains('dd national') ||
        name.contains('dd sports') ||
        name.contains('tv9') ||
        name.contains('republic') ||
        name.contains('news18') ||
        name.contains('9xm') ||
        name.contains('9x') ||
        name.contains('b4u') ||
        name.contains('mastiii') ||
        name.contains('sanskar') ||
        name.contains('aastha') ||
        name.contains('india') ||
        name.contains('bharat') ||
        name.contains('samachar') ||
        name.contains('khabar')) {
      return true;
    }
    if (country != 'US' && country != 'GB' && country != 'UK' && country != 'DE' && country != 'JP' && country != 'FR' && country != 'KR' && country != 'CA') {
      final lang = c.language.toLowerCase();
      if (lang == 'hindi' ||
          lang == 'bengali' ||
          lang == 'bangla' ||
          lang == 'tamil' ||
          lang == 'telugu' ||
          lang == 'kannada' ||
          lang == 'malayalam' ||
          lang == 'marathi' ||
          lang == 'gujarati' ||
          lang == 'punjabi' ||
          lang == 'urdu') {
        return true;
      }
    }
    return false;
  }

  /// Fetches channels with instant memory caching directly from GitHub playlists (100% Standalone)
  static Future<List<ChannelModel>> fetchChannels({bool forceRefresh = false}) async {
    await loadDeadUrls();
    final customChannels = await loadCustomChannels();

    if (!forceRefresh && _cachedChannels != null && _cachedChannels!.isNotEmpty) {
      final merged = _mergeCustomChannels(_cachedChannels!, customChannels);
      return _getFilteredChannels(merged);
    }

    final List<ChannelModel> fallbackAll = [];

    // Fetch India playlist FIRST, then other countries, then global master playlist
    final List<Future<List<ChannelModel>>> fetchFutures = [];

    // 1. India channels playlist first
    if (_countryPlaylistMap.containsKey('IN')) {
      fetchFutures.add(_fetchFromUrl(
        _countryPlaylistMap['IN']!['url']!,
        defaultGroup: _countryPlaylistMap['IN']!['name']!,
        countryCode: 'IN',
      ));
    }

    // 2. Other country playlists
    for (final entry in _countryPlaylistMap.entries) {
      if (entry.key == 'IN') continue;
      fetchFutures.add(_fetchFromUrl(
        entry.value['url']!,
        defaultGroup: entry.value['name']!,
        countryCode: entry.key,
      ));
    }

    // 3. Free-TV master playlist
    fetchFutures.add(_fetchFromUrl(
      freeTvMasterPlaylistUrl,
      defaultGroup: 'Global Live TV',
      countryCode: '',
    ));

    try {
      final results = await Future.wait(fetchFutures);
      for (final list in results) {
        fallbackAll.addAll(list);
      }
    } catch (_) {}

    if (fallbackAll.isNotEmpty) {
      final merged = _mergeCustomChannels(fallbackAll, customChannels);
      merged.sort((a, b) {
        final aIndia = isIndianChannel(a);
        final bIndia = isIndianChannel(b);
        if (aIndia && !bIndia) return -1;
        if (!aIndia && bIndia) return 1;
        return 0;
      });
      _cachedChannels = merged;
    }

    return _getFilteredChannels(_cachedChannels ?? customChannels);
  }

  static List<ChannelModel> _mergeCustomChannels(
      List<ChannelModel> base, List<ChannelModel> custom) {
    if (custom.isEmpty) return base;
    final Set<String> customUrls = custom.map((c) => c.streamUrl).toSet();
    final filteredBase = base.where((c) => !customUrls.contains(c.streamUrl)).toList();
    return [...custom, ...filteredBase];
  }

  /// Filter out dead stream URLs
  static List<ChannelModel> _getFilteredChannels(List<ChannelModel> list) {
    return list.where((ch) => !_deadStreamUrls.contains(ch.streamUrl)).toList();
  }

  /// Reports a playback failure on a stream URL.
  /// If playback fails, we check internet first, and if internet is active, we mark the URL as dead immediately.
  static Future<void> reportPlaybackFailure(String streamUrl) async {
    final hasInternet = await checkInternet();
    if (hasInternet) {
      await markUrlAsDead(streamUrl);
    }
  }

  /// Check if a channel stream URL is marked dead
  static bool isDead(String streamUrl) => _deadStreamUrls.contains(streamUrl);

  static Future<List<ChannelModel>> _fetchFromUrl(
    String url, {
    String defaultGroup = '',
    String countryCode = '',
  }) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'Accept': '*/*'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode != 200) return [];

      return _parseM3u(response.body, defaultGroup: defaultGroup, countryCode: countryCode);
    } catch (_) {
      return [];
    }
  }

  static List<ChannelModel> _parseM3u(
    String content, {
    String defaultGroup = '',
    String countryCode = '',
  }) {
    final List<ChannelModel> channels = [];
    final lines = content.split('\n');

    for (int i = 0; i < lines.length - 1; i++) {
      final line = lines[i].trim();

      if (line.startsWith('#EXTINF:')) {
        String streamUrl = '';
        for (int j = i + 1; j < lines.length; j++) {
          final nextLine = lines[j].trim();
          if (nextLine.isNotEmpty &&
              !nextLine.startsWith('#') &&
              !nextLine.startsWith('//')) {
            streamUrl = nextLine;
            i = j;
            break;
          }
        }

        if (streamUrl.isNotEmpty) {
          try {
            final channel = ChannelModel.fromM3uEntry(
              extinfLine: line,
              streamUrl: streamUrl,
              defaultGroup: defaultGroup,
              defaultCountry: countryCode,
            );
            channels.add(channel);
          } catch (_) {}
        }
      }
    }

    return channels;
  }

  /// Groups channels by country/group-title
  static Map<String, List<ChannelModel>> groupByCountry(
      List<ChannelModel> channels) {
    final Map<String, List<ChannelModel>> grouped = {};
    for (final ch in channels) {
      final key = ch.groupTitle.isNotEmpty ? ch.groupTitle : 'Other';
      grouped.putIfAbsent(key, () => []).add(ch);
    }

    final entries = grouped.entries.toList()
      ..sort((a, b) {
        if (a.key == 'India') return -1;
        if (b.key == 'India') return 1;
        return a.key.compareTo(b.key);
      });

    return Map.fromEntries(entries);
  }
}
