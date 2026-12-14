import 'package:flutter/material.dart';
import '../models/channel_model.dart';
import '../services/favourite_channels_service.dart';

class FavouriteChannelsProvider extends ChangeNotifier {
  List<ChannelModel> _favourites = [];
  bool _isLoaded = false;

  List<ChannelModel> get favourites => _favourites;
  bool get isLoaded => _isLoaded;

  bool isFavourite(ChannelModel channel) {
    return _favourites.any((f) => f.streamUrl == channel.streamUrl);
  }

  /// Load from local cache first (fast), then merge with Cloudflare D1
  Future<void> load(String userId) async {
    final local = await FavouriteChannelsService.loadLocal();
    _favourites = local;
    _isLoaded = true;
    notifyListeners();

    if (userId.isNotEmpty) {
      final remote = await FavouriteChannelsService.loadFromCloud(userId);
      if (remote.isNotEmpty) {
        final map = <String, ChannelModel>{};
        for (final ch in [...local, ...remote]) {
          map[ch.streamUrl] = ch;
        }
        _favourites = map.values.toList();
        await FavouriteChannelsService.saveLocal(_favourites);
        notifyListeners();
      }
    }
  }

  /// Toggle favourite — add or remove
  Future<void> toggle(String userId, ChannelModel channel) async {
    final isCurrentlyFav = isFavourite(channel);

    if (isCurrentlyFav) {
      _favourites.removeWhere((f) => f.streamUrl == channel.streamUrl);
    } else {
      _favourites.insert(0, channel);
    }

    notifyListeners();

    await FavouriteChannelsService.saveLocal(_favourites);

    if (userId.isNotEmpty) {
      if (isCurrentlyFav) {
        await FavouriteChannelsService.removeFromCloud(userId, channel);
      } else {
        await FavouriteChannelsService.addToCloud(userId, channel);
      }
    }
  }
}
