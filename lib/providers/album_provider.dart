import 'package:flutter/material.dart';
import '../models/album_model.dart';
import '../models/link_model.dart';
import '../services/cloudflare_api_service.dart';
import '../utils/content_filter_util.dart';

class AlbumProvider extends ChangeNotifier {
  final CloudflareApiService _api = CloudflareApiService.instance;

  List<AlbumModel> _userAlbums = [];
  List<AlbumModel> _publicAlbums = [];
  List<AlbumModel> _purchasedAlbums = [];
  bool _isLoading = false;
  String _currentUserId = '';

  final Map<String, List<LinkModel>> _albumLinksCache = {};

  List<LinkModel>? getCachedLinks(String albumId) => _albumLinksCache[albumId];

  void cacheAlbumLinks(String albumId, List<LinkModel> links) {
    _albumLinksCache[albumId] = links;
  }

  /// Live update link inside in-memory album cache
  void updateCachedLinkInAlbums(LinkModel updatedLink) {
    bool updated = false;
    for (final albumId in _albumLinksCache.keys) {
      final list = _albumLinksCache[albumId];
      if (list != null) {
        final idx = list.indexWhere((l) => l.id == updatedLink.id);
        if (idx != -1) {
          list[idx] = updatedLink;
          updated = true;
        }
      }
    }
    if (updated) notifyListeners();
  }

  /// Live remove link inside in-memory album cache & notify instantly
  void removeCachedLinkFromAlbums(String linkId) {
    bool updated = false;
    for (final albumId in _albumLinksCache.keys) {
      final list = _albumLinksCache[albumId];
      if (list != null) {
        final initialLength = list.length;
        list.removeWhere((l) => l.id == linkId);
        if (list.length != initialLength) {
          updated = true;
        }
      }
    }
    for (int i = 0; i < _userAlbums.length; i++) {
      if (_userAlbums[i].linkIds.contains(linkId)) {
        _userAlbums[i] = _userAlbums[i].copyWith(
          linkIds: _userAlbums[i].linkIds.where((id) => id != linkId).toList(),
        );
        updated = true;
      }
    }
    for (int i = 0; i < _publicAlbums.length; i++) {
      if (_publicAlbums[i].linkIds.contains(linkId)) {
        _publicAlbums[i] = _publicAlbums[i].copyWith(
          linkIds: _publicAlbums[i].linkIds.where((id) => id != linkId).toList(),
        );
        updated = true;
      }
    }
    if (updated) notifyListeners();
  }

  /// Background pre-fetch links for an album
  Future<void> prefetchAlbumLinks(AlbumModel album) async {
    if (_albumLinksCache.containsKey(album.id) &&
        _albumLinksCache[album.id]!.isNotEmpty) {
      return;
    }
    try {
      final res = await _api.fetchAlbumLinks(album.id);
      if (res.links.isNotEmpty) {
        _albumLinksCache[album.id] = res.links;
        notifyListeners();
      }
    } catch (_) {}
  }

  List<AlbumModel> get userAlbums => _userAlbums;
  List<AlbumModel> get publicAlbums => _publicAlbums;
  List<AlbumModel> get purchasedAlbums => _purchasedAlbums;
  bool get isLoading => _isLoading;
  String get currentUserId => _currentUserId;

  List<AlbumModel> get accessibleAlbums {
    final Set<String> seen = {};
    final List<AlbumModel> list = [];
    for (final a in [..._userAlbums, ..._publicAlbums, ..._purchasedAlbums]) {
      if (!seen.contains(a.id)) {
        seen.add(a.id);
        list.add(a);
      }
    }
    list.sort((a, b) {
      final orderCompare = a.sortOrder.compareTo(b.sortOrder);
      if (orderCompare != 0) return orderCompare;
      return b.createdAt.compareTo(a.createdAt);
    });
    return list;
  }

  List<AlbumModel> get rootAlbums {
    return accessibleAlbums
        .where((a) => a.parentAlbumId == null || a.parentAlbumId!.trim().isEmpty)
        .toList();
  }

  List<AlbumModel> get rootUserAlbums {
    return _userAlbums
        .where((a) => a.parentAlbumId == null || a.parentAlbumId!.trim().isEmpty)
        .toList();
  }

  bool isAlbumUnlocked(AlbumModel album, String currentUserId) {
    return album.isUnlockedForUser(currentUserId,
        allAlbums: [..._userAlbums, ..._publicAlbums, ..._purchasedAlbums]);
  }

  bool isAlbumPublic(AlbumModel album) {
    return album.isPublic || album.isPaid;
  }

  List<AlbumModel> get rootPublicAlbums {
    final Set<String> seen = {};
    final List<AlbumModel> list = [];
    for (final a in _publicAlbums) {
      if (a.isPublic || a.isPaid || isAlbumPublic(a)) {
        if (!seen.contains(a.id)) {
          seen.add(a.id);
          list.add(a);
        }
      }
    }
    return list;
  }

  List<AlbumModel> getFilteredRootPublicAlbums(List<LinkModel> allLinks,
      {String currentUserId = ''}) {
    final Set<String> seen = {};
    final List<AlbumModel> list = [];
    for (final a in _publicAlbums) {
      if (a.isPublic || a.isPaid || isAlbumPublic(a)) {
        if (!seen.contains(a.id)) {
          if (ContentFilterUtil.isAlbumVisible(a, allLinks,
              isPublicContext: true,
              currentUserId: currentUserId,
              allAlbums: _publicAlbums)) {
            seen.add(a.id);
            list.add(a);
          }
        }
      }
    }
    return list;
  }

  void notifyFeedUpdate() {
    notifyListeners();
  }

  AlbumProvider();

  /// Fetch User, Public, and Purchased Albums from Cloudflare D1
  Future<void> loadAlbums(String currentUserId) async {
    _currentUserId = currentUserId;
    if (currentUserId.isEmpty) return;

    try {
      final results = await Future.wait([
        _api.fetchAlbums(scope: 'mine'),
        _api.fetchAlbums(scope: 'public'),
        _api.fetchAlbums(scope: 'purchased'),
      ]);

      _userAlbums = _deduplicateById(results[0]);
      _publicAlbums = _deduplicateById(results[1]);
      _purchasedAlbums = _deduplicateById(results[2]);
      notifyListeners();
    } catch (e) {
      debugPrint('AlbumProvider.loadAlbums error: $e');
    }
  }

  List<AlbumModel> _deduplicateById(List<AlbumModel> raw) {
    final Set<String> seen = {};
    final List<AlbumModel> list = [];
    for (final a in raw) {
      if (!seen.contains(a.id)) {
        seen.add(a.id);
        list.add(a);
      }
    }
    return list;
  }

  Future<AlbumModel> createAlbum({
    required String userId,
    required String userName,
    required String userAvatar,
    required String title,
    required String description,
    required bool isPublic,
    String coverUrl = '',
    bool isPaid = false,
    double price = 0.0,
    String saleType = 'lifetime',
    String subscriptionDuration = '1_month',
    Map<String, double> tierPrices = const {},
    String demoLinkId = '',
    String demoLinkTitle = '',
    String demoLinkUrl = '',
    String? parentAlbumId,
    String? parentAlbumTitle,
    bool thumbnailIsPortrait = false,
  }) async {
    _isLoading = true;
    notifyListeners();

    final newAlbum = AlbumModel(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      userId: userId,
      userName: userName,
      userAvatar: userAvatar,
      title: title,
      description: description,
      isPublic: isPublic,
      createdAt: DateTime.now(),
      coverUrl: coverUrl,
      linkIds: [],
      isPaid: isPaid,
      price: price,
      saleType: saleType,
      subscriptionDuration: subscriptionDuration,
      tierPrices: tierPrices,
      purchasedUserIds: [],
      demoLinkId: demoLinkId,
      demoLinkTitle: demoLinkTitle,
      demoLinkUrl: demoLinkUrl,
      parentAlbumId: parentAlbumId,
      parentAlbumTitle: parentAlbumTitle,
      thumbnailIsPortrait: thumbnailIsPortrait,
    );

    _userAlbums.insert(0, newAlbum);
    if (isPublic) {
      _publicAlbums.insert(0, newAlbum);
    }

    try {
      final created = await _api.createAlbum(newAlbum);
      _updateLocalAlbumLists(created);
    } catch (e) {
      debugPrint('createAlbum error: $e');
    }

    if (parentAlbumId != null && parentAlbumId.isNotEmpty) {
      await addSubAlbumToParent(parentAlbumId, newAlbum.id);
    }

    _isLoading = false;
    notifyListeners();
    return newAlbum;
  }

  Future<void> addSubAlbumToParent(
      String parentAlbumId, String childAlbumId) async {
    final parent = getAlbumById(parentAlbumId);
    if (parent != null && !parent.subAlbumIds.contains(childAlbumId)) {
      final updatedSubAlbumIds = List<String>.from(parent.subAlbumIds)
        ..add(childAlbumId);
      final updatedParent = parent.copyWith(subAlbumIds: updatedSubAlbumIds);
      _updateLocalAlbumLists(updatedParent);
      try {
        await _api.updateAlbum(updatedParent);
        await propagateCountDeltas(parentAlbumId,
            deltaSubAlbums: 1, includeStartSubAlbumDelta: true);
      } catch (e) {
        debugPrint('addSubAlbumToParent error: $e');
      }
    }
  }

  List<AlbumModel> getSubAlbums(String parentAlbumId) {
    if (parentAlbumId.isEmpty) return [];
    final parent = getAlbumById(parentAlbumId);
    final Set<String> seen = {};
    final List<AlbumModel> list = [];
    for (final a in [..._userAlbums, ..._publicAlbums, ..._purchasedAlbums]) {
      if (!seen.contains(a.id)) {
        if (a.parentAlbumId == parentAlbumId ||
            (parent != null && parent.subAlbumIds.contains(a.id))) {
          seen.add(a.id);
          list.add(a);
        }
      }
    }
    return list;
  }

  void _updateLocalAlbumLists(AlbumModel updatedAlbum) {
    final uIdx = _userAlbums.indexWhere((a) => a.id == updatedAlbum.id);
    if (uIdx != -1) _userAlbums[uIdx] = updatedAlbum;

    final pIdx = _publicAlbums.indexWhere((a) => a.id == updatedAlbum.id);
    final isEffPublic = updatedAlbum.isPublic || updatedAlbum.isPaid;
    if (pIdx != -1) {
      if (isEffPublic) {
        _publicAlbums[pIdx] = updatedAlbum;
      } else {
        _publicAlbums.removeAt(pIdx);
      }
    } else if (isEffPublic) {
      _publicAlbums.insert(0, updatedAlbum);
    }

    final purIdx = _purchasedAlbums.indexWhere((a) => a.id == updatedAlbum.id);
    if (purIdx != -1) {
      _purchasedAlbums[purIdx] = updatedAlbum;
    } else if (_currentUserId.isNotEmpty &&
        updatedAlbum.isPurchasedBy(_currentUserId)) {
      _purchasedAlbums.insert(0, updatedAlbum);
    }
  }

  void markAlbumPurchasedLocally(AlbumModel updatedAlbum) {
    _updateLocalAlbumLists(updatedAlbum);
    notifyListeners();
  }

  Future<void> updateAlbum(AlbumModel updatedAlbum) async {
    _isLoading = true;
    notifyListeners();

    _updateLocalAlbumLists(updatedAlbum);

    try {
      final saved = await _api.updateAlbum(updatedAlbum);
      _updateLocalAlbumLists(saved);
    } catch (e) {
      debugPrint('updateAlbum error: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> updateAlbumsSequence(
      List<Map<String, dynamic>> orderMapList) async {
    try {
      await _api.reorderAlbums(orderMapList);
      await loadAlbums(_currentUserId);
    } catch (e) {
      debugPrint('updateAlbumsSequence error: $e');
    }
    notifyListeners();
  }

  void removeAlbumFromLocalState(String albumId) {
    _userAlbums.removeWhere((a) => a.id == albumId);
    _publicAlbums.removeWhere((a) => a.id == albumId);
    _purchasedAlbums.removeWhere((a) => a.id == albumId);
    notifyListeners();
  }

  Future<void> deleteAlbum(String albumId) async {
    final target = getAlbumById(albumId);
    if (target != null &&
        target.parentAlbumId != null &&
        target.parentAlbumId!.isNotEmpty) {
      await propagateCountDeltas(
        target.parentAlbumId,
        deltaVideos: -(target.videoCount),
        deltaPhotos: -(target.photoCount),
        deltaSubAlbums: -1,
        includeStartSubAlbumDelta: true,
      );
    }

    removeAlbumFromLocalState(albumId);
    try {
      await _api.deleteAlbum(albumId);
    } catch (e) {
      debugPrint('deleteAlbum error: $e');
    }
  }

  Future<void> addLinkToAlbum(String albumId, String linkId,
      {bool isImage = false}) async {
    final targetAlbum = getAlbumById(albumId);
    if (targetAlbum != null && !targetAlbum.linkIds.contains(linkId)) {
      final updatedList = List<String>.from(targetAlbum.linkIds)..add(linkId);
      final updatedAlbum = targetAlbum.copyWith(linkIds: updatedList);
      _updateLocalAlbumLists(updatedAlbum);
      notifyListeners();

      try {
        await _api.modifyAlbumLink(albumId, linkId, remove: false);
        await propagateCountDeltas(albumId,
            deltaVideos: isImage ? 0 : 1, deltaPhotos: isImage ? 1 : 0);
      } catch (e) {
        debugPrint('addLinkToAlbum error: $e');
      }
    }
  }

  Future<void> removeLinkFromAlbum(String albumId, String linkId,
      {bool isImage = false}) async {
    final targetAlbum = getAlbumById(albumId);
    if (targetAlbum != null && targetAlbum.linkIds.contains(linkId)) {
      final updatedList = List<String>.from(targetAlbum.linkIds)..remove(linkId);
      final updatedAlbum = targetAlbum.copyWith(linkIds: updatedList);
      _updateLocalAlbumLists(updatedAlbum);
      notifyListeners();

      try {
        await _api.modifyAlbumLink(albumId, linkId, remove: true);
        await propagateCountDeltas(albumId,
            deltaVideos: isImage ? 0 : -1, deltaPhotos: isImage ? -1 : 0);
      } catch (e) {
        debugPrint('removeLinkFromAlbum error: $e');
      }
    }
  }

  Future<void> propagateCountDeltas(
    String? startAlbumId, {
    int deltaVideos = 0,
    int deltaPhotos = 0,
    int deltaSubAlbums = 0,
    bool includeStartSubAlbumDelta = true,
  }) async {
    if (startAlbumId == null || startAlbumId.trim().isEmpty) return;
    if (deltaVideos == 0 && deltaPhotos == 0 && deltaSubAlbums == 0) return;

    final Set<String> visited = {};
    String? currId = startAlbumId;

    while (currId != null &&
        currId.trim().isNotEmpty &&
        !visited.contains(currId)) {
      visited.add(currId);
      final currentAlbum = getAlbumById(currId);
      if (currentAlbum == null) break;

      final int subDelta = (currId == startAlbumId && !includeStartSubAlbumDelta)
          ? 0
          : deltaSubAlbums;

      final updatedAlbum = currentAlbum.copyWith(
        videoCount: (currentAlbum.videoCount + deltaVideos).clamp(0, 9999999),
        photoCount: (currentAlbum.photoCount + deltaPhotos).clamp(0, 9999999),
        subAlbumCount:
            (currentAlbum.subAlbumCount + subDelta).clamp(0, 9999999),
      );

      _updateLocalAlbumLists(updatedAlbum);
      currId = currentAlbum.parentAlbumId;
    }
    notifyListeners();

    try {
      await _api.propagateAlbumCounts(
        startAlbumId,
        deltaVideos: deltaVideos,
        deltaPhotos: deltaPhotos,
        deltaSubAlbums: deltaSubAlbums,
        includeStartSubAlbumDelta: includeStartSubAlbumDelta,
      );
    } catch (e) {
      debugPrint('propagateCountDeltas error: $e');
    }
  }

  Future<void> toggleDemoLink(String albumId, String linkId) async {
    final album = getAlbumById(albumId);
    if (album == null) return;

    final updatedDemos = List<String>.from(album.demoLinkIds);
    if (updatedDemos.contains(linkId)) {
      updatedDemos.remove(linkId);
    } else {
      updatedDemos.add(linkId);
    }

    final updatedAlbum = album.copyWith(demoLinkIds: updatedDemos);
    _updateLocalAlbumLists(updatedAlbum);
    notifyListeners();
    try {
      await _api.updateAlbum(updatedAlbum);
    } catch (e) {
      debugPrint('toggleDemoLink error: $e');
    }
  }

  Future<void> reorderAlbumSequence(
    String albumId, {
    required List<String> subAlbumIds,
    required List<String> linkIds,
  }) async {
    final album = getAlbumById(albumId);
    if (album == null) return;

    final updatedAlbum = album.copyWith(
      subAlbumIds: subAlbumIds,
      linkIds: linkIds,
    );

    _updateLocalAlbumLists(updatedAlbum);
    _albumLinksCache.remove(albumId);
    notifyListeners();

    try {
      await _api.updateAlbum(updatedAlbum);
      final orderPayload = <Map<String, dynamic>>[];
      for (int i = 0; i < subAlbumIds.length; i++) {
        orderPayload.add({'id': subAlbumIds[i], 'sortOrder': i});
        final subAlbum = getAlbumById(subAlbumIds[i]);
        if (subAlbum != null) {
          _updateLocalAlbumLists(subAlbum.copyWith(sortOrder: i));
        }
      }
      if (orderPayload.isNotEmpty) {
        await _api.reorderAlbums(orderPayload);
      }
    } catch (e) {
      debugPrint('reorderAlbumSequence error: $e');
    }
    notifyListeners();
  }

  Future<void> toggleBookmarkAlbum(
      String currentUserId, AlbumModel album) async {
    if (currentUserId.isEmpty) return;
    final updatedSaved = List<String>.from(album.savedByUsers);
    if (updatedSaved.contains(currentUserId)) {
      updatedSaved.remove(currentUserId);
    } else {
      updatedSaved.add(currentUserId);
    }
    final updatedAlbum = album.copyWith(savedByUsers: updatedSaved);
    _updateLocalAlbumLists(updatedAlbum);
    notifyListeners();
    try {
      await _api.toggleAlbumBookmark(album.id);
    } catch (e) {
      debugPrint('toggleBookmarkAlbum error: $e');
    }
  }

  List<AlbumModel> getBookmarkedAlbums(String currentUserId) {
    if (currentUserId.isEmpty) return [];
    final Set<String> seen = {};
    final List<AlbumModel> results = [];
    for (final a in [..._userAlbums, ..._publicAlbums, ..._purchasedAlbums]) {
      if (!seen.contains(a.id) && a.isSavedBy(currentUserId)) {
        seen.add(a.id);
        results.add(a);
      }
    }
    return results;
  }

  AlbumModel? getAlbumById(String albumId) {
    final Set<String> seen = {};
    for (final a in [..._userAlbums, ..._publicAlbums, ..._purchasedAlbums]) {
      if (!seen.contains(a.id) && a.id == albumId) return a;
    }
    return null;
  }

  void updateUserProfileData({
    required String userId,
    String? newName,
  }) {
    if (userId.isEmpty || newName == null || newName.isEmpty) return;

    bool updated = false;

    AlbumModel updateAlbumData(AlbumModel item) {
      if (item.userId == userId) {
        updated = true;
        return item.copyWith(userName: newName);
      }
      return item;
    }

    _userAlbums = _userAlbums.map(updateAlbumData).toList();
    _publicAlbums = _publicAlbums.map(updateAlbumData).toList();
    _purchasedAlbums = _purchasedAlbums.map(updateAlbumData).toList();

    if (updated) {
      notifyListeners();
    }
  }
}
