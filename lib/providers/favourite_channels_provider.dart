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

  /// Load from local cache first (fast), then merge with Firebase
  Future<void> load(String userId) async {
    // 1. Load local immediately
    final local = await FavouriteChannelsService.loadLocal();
    _favourites = local;
    _isLoaded = true;
    notifyListeners();

    // 2. Merge with Firebase in background
    if (userId.isNotEmpty) {
      final remote = await FavouriteChannelsService.loadFromFirebase(userId);
      if (remote.isNotEmpty) {
        // Merge: remote overrides local (de-duplicate by streamUrl)
        final map = <String, ChannelModel>{};
        for (final ch in [...local, ...remote]) {
          map[ch.streamUrl] = ch;
        }
        _favourites = map.values.toList();
        // Persist merged list locally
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

    // Persist locally
    await FavouriteChannelsService.saveLocal(_favourites);

    // Sync to Firebase
    if (userId.isNotEmpty) {
      if (isCurrentlyFav) {
        await FavouriteChannelsService.removeFromFirebase(userId, channel);
      } else {
        await FavouriteChannelsService.addToFirebase(userId, channel);
      }
    }
  }
}
