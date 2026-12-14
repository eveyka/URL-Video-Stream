import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/channel_model.dart';
import 'cloudflare_api_service.dart';

/// Manages favourite channels — stored both locally (SharedPreferences) and
/// in Cloudflare D1 via Worker API.
class FavouriteChannelsService {
  static const _localKey = 'fav_channels_v1';
  static final CloudflareApiService _api = CloudflareApiService.instance;

  // ── Local SharedPreferences ───────────────────────────────────────────────

  static Future<List<ChannelModel>> loadLocal() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_localKey);
    if (raw == null) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => _channelFromMap(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveLocal(List<ChannelModel> channels) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _localKey,
      jsonEncode(channels.map(_channelToMap).toList()),
    );
  }

  static bool isLocallyFavourited(
      List<ChannelModel> favourites, ChannelModel channel) {
    return favourites.any((f) => f.streamUrl == channel.streamUrl);
  }

  // ── Cloudflare D1 ─────────────────────────────────────────────────────────

  static Future<void> addToCloud(String userId, ChannelModel ch) async {
    if (userId.isEmpty) return;
    try {
      await _api.addFavouriteChannel(ch);
    } catch (e) {
      debugPrint('FavouriteChannels addToCloud error: $e');
    }
  }

  static Future<void> removeFromCloud(String userId, ChannelModel ch) async {
    if (userId.isEmpty) return;
    try {
      await _api.removeFavouriteChannel(ch);
    } catch (e) {
      debugPrint('FavouriteChannels removeFromCloud error: $e');
    }
  }

  static Future<List<ChannelModel>> loadFromCloud(String userId) async {
    if (userId.isEmpty) return [];
    try {
      return await _api.fetchFavouriteChannels();
    } catch (e) {
      debugPrint('FavouriteChannels loadFromCloud error: $e');
      return [];
    }
  }

  // ── Serialization ─────────────────────────────────────────────────────────

  static Map<String, dynamic> _channelToMap(ChannelModel ch) => {
        'name': ch.name,
        'logoUrl': ch.logoUrl,
        'streamUrl': ch.streamUrl,
        'country': ch.country,
        'groupTitle': ch.groupTitle,
        'tvgId': ch.tvgId,
        'language': ch.language,
        'quality': ch.quality,
        'isYouTube': ch.isYouTube,
        'isTwitch': ch.isTwitch,
      };

  static ChannelModel _channelFromMap(Map<String, dynamic> m) => ChannelModel(
        name: m['name'] as String? ?? '',
        logoUrl: m['logoUrl'] as String? ?? '',
        streamUrl: m['streamUrl'] as String? ?? '',
        country: m['country'] as String? ?? '',
        groupTitle: m['groupTitle'] as String? ?? '',
        tvgId: m['tvgId'] as String? ?? '',
        language: m['language'] as String? ?? '',
        quality: m['quality'] as String? ?? '',
        isYouTube: m['isYouTube'] as bool? ?? false,
        isTwitch: m['isTwitch'] as bool? ?? false,
      );
}
