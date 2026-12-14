import 'package:flutter/material.dart';
import '../models/link_model.dart';
import '../services/cloudflare_api_service.dart';
import '../services/url_extractor_service.dart';
import '../services/watch_history_service.dart';
import '../utils/content_filter_util.dart';

class LinkProvider extends ChangeNotifier {
  final CloudflareApiService _api = CloudflareApiService.instance;

  List<LinkModel> _publicLinks = [];
  List<LinkModel> _uploadedLinks = [];
  List<LinkModel> _savedLinks = [];
  String _selectedCategory = "All";
  String _searchQuery = "";
  bool _isLoading = false;
  String _currentUserId = '';

  List<LinkModel> _watchHistoryLinks = [];
  final Set<String> _deletedLinkIds = {};

  bool isLinkDeleted(String id) => _deletedLinkIds.contains(id);

  List<LinkModel> get publicLinks => _publicLinks;
  List<LinkModel> get uploadedLinks => _uploadedLinks;
  List<LinkModel> get savedLinks => _savedLinks;
  List<LinkModel> get allRawLinks =>
      [..._publicLinks, ..._uploadedLinks, ..._savedLinks];
  List<LinkModel> get watchHistoryLinks => _watchHistoryLinks
      .where((link) =>
          ContentFilterUtil.isLinkVisible(link, isPublicContext: false))
      .toList();
  String get selectedCategory => _selectedCategory;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String get currentUserId => _currentUserId;

  LinkProvider();

  /// Fetch public, uploaded, saved, and watch history links from Cloudflare D1
  Future<void> loadLinks(String currentUserId, {bool shuffleInitial = true}) async {
    _currentUserId = currentUserId;
    if (currentUserId.isEmpty) return;

    try {
      final results = await Future.wait([
        _api.fetchLinks(scope: 'public', limit: 60),
        _api.fetchLinks(scope: 'uploaded', limit: 100),
        _api.fetchLinks(scope: 'saved', limit: 100),
        _api.fetchWatchHistory(limit: 200),
      ]);

      final publicRaw = results[0] as List<LinkModel>;
      final uploadedRaw = results[1] as List<LinkModel>;
      final savedRaw = results[2] as List<LinkModel>;
      final historyRaw = results[3] as List<Map<String, dynamic>>;

      final uniquePublic = _dedupeByUrl(publicRaw);
      if (_publicLinks.isEmpty && shuffleInitial) {
        uniquePublic.shuffle();
        _publicLinks = uniquePublic;
      } else {
        _publicLinks = uniquePublic;
      }

      _uploadedLinks = _dedupeByUrl(uploadedRaw);
      _savedLinks = _dedupeByUrl(
        savedRaw.where((l) => l.isSavedBy(currentUserId)).toList(),
      );

      _watchHistoryLinks = historyRaw.map((item) {
        final linkId = item['linkId']?.toString() ?? '';
        return LinkModel(
          id: linkId,
          userId: item['userId']?.toString() ?? currentUserId,
          title: item['title']?.toString() ?? 'Saved Video',
          originalUrl: item['originalUrl']?.toString() ?? '',
          extractedMp4Url: item['extractedMp4Url']?.toString(),
          thumbnailUrl: item['thumbnailUrl']?.toString() ?? '',
          category: item['category']?.toString() ?? 'Other',
          isPortrait: item['isPortrait'] == true || item['isPortrait'] == 1,
          createdAt: item['watchedAt'] != null
              ? (DateTime.tryParse(item['watchedAt'].toString()) ??
                  DateTime.now())
              : DateTime.now(),
        );
      }).toList();

      notifyListeners();
    } catch (e) {
      debugPrint('LinkProvider.loadLinks error: $e');
    }
  }

  List<LinkModel> _dedupeByUrl(List<LinkModel> raw) {
    final List<LinkModel> uniqueList = [];
    final Set<String> seenUrls = {};
    for (final item in raw) {
      final norm = _normalizeUrlForComparison(item.originalUrl);
      final key = norm.isNotEmpty ? norm : item.id;
      if (!seenUrls.contains(key)) {
        seenUrls.add(key);
        uniqueList.add(item);
      }
    }
    return uniqueList;
  }

  /// Randomize / Shuffle Public Feed Links dynamically
  void shufflePublicFeed() {
    _publicLinks.shuffle();
    notifyListeners();
  }

  /// Trigger UI update across public feed listeners
  void notifyFeedUpdate() {
    notifyListeners();
  }

  // Filtered Public Feed Links
  List<LinkModel> get filteredPublicLinks {
    return _publicLinks.where((link) {
      if (!ContentFilterUtil.isLinkVisible(link,
          isPublicContext: true, currentUserId: _currentUserId)) {
        return false;
      }
      final matchesCategory =
          _selectedCategory == "All" || link.category == _selectedCategory;
      final matchesSearch = _searchQuery.isEmpty ||
          link.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          link.originalUrl.toLowerCase().contains(_searchQuery.toLowerCase());
      return matchesCategory && matchesSearch;
    }).toList();
  }

  // Filtered Uploaded Links
  List<LinkModel> get filteredUploadedLinks {
    return _uploadedLinks.where((link) {
      if (!ContentFilterUtil.isLinkVisible(link,
          isPublicContext: false, currentUserId: _currentUserId)) return false;
      return _searchQuery.isEmpty ||
          link.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          link.originalUrl.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();
  }

  // Filtered Saved Links (Only actively bookmarked links by current user)
  List<LinkModel> get filteredSavedLinks {
    return _savedLinks.where((link) {
      if (!ContentFilterUtil.isLinkVisible(link,
          isPublicContext: false, currentUserId: _currentUserId)) return false;
      final isSaved =
          _currentUserId.isNotEmpty ? link.isSavedBy(_currentUserId) : true;
      final matchesSearch = _searchQuery.isEmpty ||
          link.title.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          link.originalUrl.toLowerCase().contains(_searchQuery.toLowerCase());
      return isSaved && matchesSearch;
    }).toList();
  }

  List<LinkModel> get recentHistory => watchHistoryLinks;

  List<LinkModel> get extractedVideos {
    return _uploadedLinks
        .where((link) =>
            link.isExtracted &&
            ContentFilterUtil.isLinkVisible(link,
                isPublicContext: false, currentUserId: _currentUserId))
        .toList();
  }

  void setCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  bool isUrlAlreadySaved(String url, {String? mp4Url}) {
    return getExistingLink(url, mp4Url: mp4Url) != null;
  }

  LinkModel? getExistingLink(String url, {String? mp4Url}) {
    final cleanUrl = _normalizeUrlForComparison(url);
    final cleanMp4 = mp4Url != null ? _normalizeUrlForComparison(mp4Url) : '';

    if (cleanUrl.isEmpty && cleanMp4.isEmpty) return null;

    bool matches(LinkModel link) {
      final orig = _normalizeUrlForComparison(link.originalUrl);
      final mp4 = _normalizeUrlForComparison(link.extractedMp4Url ?? '');

      if (cleanUrl.isNotEmpty &&
          (orig == cleanUrl || (mp4.isNotEmpty && mp4 == cleanUrl))) {
        return true;
      }
      if (cleanMp4.isNotEmpty &&
          (mp4 == cleanMp4 || (orig.isNotEmpty && orig == cleanMp4))) {
        return true;
      }
      return false;
    }

    for (final link in allRawLinks) {
      if (matches(link)) return link;
    }
    return null;
  }

  static String _normalizeUrlForComparison(String rawUrl) {
    if (rawUrl.trim().isEmpty) return '';
    try {
      String clean = rawUrl.trim().toLowerCase();
      clean = clean.split('#').first.replaceAll(RegExp(r'/+$'), '');

      final uri = Uri.parse(clean);
      final host = uri.host.replaceFirst(RegExp(r'^(?:www\.|m\.)'), '');
      String path = uri.path.replaceAll(RegExp(r'/+$'), '');

      if (host.contains('pornhub')) {
        final vk = uri.queryParameters['viewkey'];
        if (vk != null && vk.isNotEmpty) {
          return 'pornhub_vk_$vk';
        }
      }
      if (host.contains('youtube') || host.contains('youtu.be')) {
        final v = uri.queryParameters['v'];
        if (v != null && v.isNotEmpty) {
          return 'youtube_v_$v';
        }
        final ytShortsMatch =
            RegExp(r'/(?:shorts|embed|v|live)/([a-zA-Z0-9_-]+)')
                .firstMatch(path);
        if (ytShortsMatch != null) {
          return 'youtube_v_${ytShortsMatch.group(1)}';
        }
        if (host.contains('youtu.be')) {
          final id = path.replaceFirst('/', '');
          if (id.isNotEmpty) return 'youtube_v_$id';
        }
      }

      if (host.contains('xvideos')) {
        final xvMatch = RegExp(r'video(\d+)').firstMatch(path);
        if (xvMatch != null) return 'xvideos_id_${xvMatch.group(1)}';
      }

      if (host.contains('indiansexstories')) {
        final segments = path.split('/').where((s) => s.isNotEmpty).toList();
        final slug = segments.isNotEmpty ? segments.last : path;
        return 'indiansexstories_$slug';
      }

      final allowedParams = <String, String>{};
      uri.queryParameters.forEach((key, value) {
        final kLower = key.toLowerCase();
        if (!kLower.startsWith('utm_') &&
            kLower != 'ref' &&
            kLower != 'fbclid' &&
            kLower != 'igshid' &&
            kLower != 'feature' &&
            kLower != 's' &&
            kLower != 't') {
          allowedParams[key] = value;
        }
      });

      final sortedQuery = allowedParams.entries.toList()
        ..sort((a, b) => a.key.compareTo(b.key));
      final queryString =
          sortedQuery.map((e) => '${e.key}=${e.value}').join('&');

      return '$host$path${queryString.isNotEmpty ? '?$queryString' : ''}';
    } catch (_) {
      return rawUrl.trim().toLowerCase().replaceAll(RegExp(r'/+$'), '');
    }
  }

  // Toggle Bookmark / Save Link Action
  Future<void> toggleBookmarkLink(String userId, LinkModel link) async {
    final isSaved = link.isSavedBy(userId);
    final updatedSavedList = List<String>.from(link.savedByUsers);

    if (isSaved) {
      updatedSavedList.remove(userId);
      _savedLinks.removeWhere((item) => item.id == link.id);
    } else {
      updatedSavedList.add(userId);
      if (!_savedLinks.any((item) => item.id == link.id)) {
        _savedLinks.insert(0, link.copyWith(savedByUsers: updatedSavedList));
      }
    }

    final updatedLink = link.copyWith(savedByUsers: updatedSavedList);

    final pIdx = _publicLinks.indexWhere((item) => item.id == link.id);
    if (pIdx != -1) _publicLinks[pIdx] = updatedLink;

    final uIdx = _uploadedLinks.indexWhere((item) => item.id == link.id);
    if (uIdx != -1) _uploadedLinks[uIdx] = updatedLink;

    notifyListeners();

    try {
      await _api.toggleLinkBookmark(link.id);
    } catch (e) {
      debugPrint('toggleBookmarkLink error: $e');
    }
  }

  // Add Link
  Future<bool> addLink(LinkModel link) async {
    _isLoading = true;
    notifyListeners();

    try {
      final existing =
          getExistingLink(link.originalUrl, mp4Url: link.extractedMp4Url);
      if (existing != null) {
        final updated = existing.copyWith(
          title: (link.title.isNotEmpty &&
                  link.title != 'Saved Video Link' &&
                  link.title != 'Untitled Link')
              ? link.title
              : existing.title,
          extractedMp4Url: (link.extractedMp4Url != null &&
                  link.extractedMp4Url!.isNotEmpty)
              ? link.extractedMp4Url
              : existing.extractedMp4Url,
          thumbnailUrl:
              link.thumbnailUrl.isNotEmpty ? link.thumbnailUrl : existing.thumbnailUrl,
          isPublic: link.isPublic || existing.isPublic,
        );
        await updateLink(updated);
        _isLoading = false;
        notifyListeners();
        return true;
      }

      _uploadedLinks.insert(0, link);
      if (link.isPublic) {
        _publicLinks.insert(0, link);
      }

      final saved = await _api.createOrUpsertLink(link);
      final uIdx = _uploadedLinks.indexWhere((i) => i.id == link.id);
      if (uIdx != -1) _uploadedLinks[uIdx] = saved;
      final pIdx = _publicLinks.indexWhere((i) => i.id == link.id);
      if (pIdx != -1) _publicLinks[pIdx] = saved;

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('addLink error: $e');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  // Extract MP4 for Link
  Future<ExtractionResult> extractMp4ForLink(LinkModel link) async {
    _isLoading = true;
    notifyListeners();

    final result = await UrlExtractorService.extractMediaUrl(link.originalUrl);

    if (result.success && result.extractedMp4Url != null) {
      final shouldUpdateTitle = !link.hasCustomTitle &&
          (result.title != null && result.title!.isNotEmpty);

      final newTitle = shouldUpdateTitle ? result.title! : link.title;

      final newCategory = (result.category != null &&
              result.category!.isNotEmpty &&
              result.category != 'Other')
          ? result.category!
          : link.category;

      final isCurrentR2 = link.thumbnailUrl.contains('r2.cloudflarestorage.com') ||
          link.thumbnailUrl.contains('pub-') ||
          link.thumbnailUrl.contains('/r2-stream');
      final isResultR2 = result.thumbnailUrl != null &&
          (result.thumbnailUrl!.contains('r2.cloudflarestorage.com') ||
              result.thumbnailUrl!.contains('pub-') ||
              result.thumbnailUrl!.contains('/r2-stream'));

      final shouldUpdateThumbnail = !link.hasCustomThumbnail &&
          (result.thumbnailUrl != null && result.thumbnailUrl!.isNotEmpty) &&
          (!isCurrentR2 || isResultR2);

      final newThumbnailUrl =
          shouldUpdateThumbnail ? result.thumbnailUrl! : link.thumbnailUrl;

      final updatedLink = link.copyWith(
        extractedMp4Url: (result.extractedMp4Url != null &&
                UrlExtractorService.shouldSaveExtractedUrl(
                    result.extractedMp4Url!))
            ? result.extractedMp4Url
            : null,
        title: newTitle,
        category: newCategory,
        thumbnailUrl: newThumbnailUrl,
        duration: (result.duration != null && result.duration!.isNotEmpty)
            ? result.duration
            : link.duration,
        videoUploadDate: (result.videoUploadDate != null &&
                result.videoUploadDate!.isNotEmpty)
            ? result.videoUploadDate
            : link.videoUploadDate,
        hasCustomThumbnail: link.hasCustomThumbnail,
        hasCustomTitle: link.hasCustomTitle,
        extractedAt: DateTime.now(),
      );

      _replaceLinkInLists(updatedLink);
      _isLoading = false;
      notifyListeners();

      WatchHistoryService.updateEntryLink(updatedLink);
      if (updatedLink.userId == _currentUserId && _currentUserId.isNotEmpty) {
        try {
          await _api.updateLink(updatedLink);
        } catch (e) {
          debugPrint('extractMp4ForLink persist error: $e');
        }
      }
    } else {
      _isLoading = false;
      notifyListeners();
    }

    return result;
  }

  void _replaceLinkInLists(LinkModel updatedLink) {
    final uIdx = _uploadedLinks.indexWhere((item) => item.id == updatedLink.id);
    if (uIdx != -1) _uploadedLinks[uIdx] = updatedLink;

    final sIdx = _savedLinks.indexWhere((item) => item.id == updatedLink.id);
    if (sIdx != -1) _savedLinks[sIdx] = updatedLink;

    final pIdx = _publicLinks.indexWhere((item) => item.id == updatedLink.id);
    if (pIdx != -1) {
      if (updatedLink.isPublic) {
        _publicLinks[pIdx] = updatedLink;
      } else {
        _publicLinks.removeAt(pIdx);
      }
    } else if (updatedLink.isPublic) {
      _publicLinks.insert(0, updatedLink);
    }

    final wIdx =
        _watchHistoryLinks.indexWhere((item) => item.id == updatedLink.id);
    if (wIdx != -1) _watchHistoryLinks[wIdx] = updatedLink;
  }

  // Update Link (Instant Optimistic Update across all feeds & watch history)
  Future<bool> updateLink(LinkModel updatedLink) async {
    _replaceLinkInLists(updatedLink);
    notifyListeners();

    WatchHistoryService.updateEntryLink(updatedLink);
    if (_currentUserId.isNotEmpty) {
      _api.saveWatchHistory(linkId: updatedLink.id, link: updatedLink).catchError((_) {});
    }

    try {
      await _api.updateLink(updatedLink);
      return true;
    } catch (e) {
      debugPrint('updateLink error: $e');
      return false;
    }
  }

  /// Live update real video duration from player (persists only if owner)
  Future<void> updateVideoDuration(String linkId, String duration) async {
    if (linkId.isEmpty || duration.isEmpty) return;

    bool updated = false;
    LinkModel? ownedTarget;

    LinkModel updateDuration(LinkModel item) {
      if (item.id == linkId && item.duration != duration) {
        updated = true;
        final next = item.copyWith(duration: duration);
        if (next.userId == _currentUserId && _currentUserId.isNotEmpty) {
          ownedTarget = next;
        }
        return next;
      }
      return item;
    }

    _uploadedLinks = _uploadedLinks.map(updateDuration).toList();
    _savedLinks = _savedLinks.map(updateDuration).toList();
    _publicLinks = _publicLinks.map(updateDuration).toList();
    _watchHistoryLinks = _watchHistoryLinks.map(updateDuration).toList();

    if (updated) {
      notifyListeners();
    }

    if (ownedTarget != null) {
      try {
        await _api.updateLink(ownedTarget!);
      } catch (e) {
        debugPrint('updateVideoDuration error: $e');
      }
    }
  }

  /// Live update user name and avatar across all cached link lists
  void updateUserProfileData({
    required String userId,
    String? newName,
    String? newAvatar,
  }) {
    if (userId.isEmpty) return;

    bool updated = false;

    LinkModel updateLinkData(LinkModel item) {
      if (item.userId == userId) {
        updated = true;
        return item.copyWith(
          userName:
              (newName != null && newName.isNotEmpty) ? newName : item.userName,
          userAvatar: (newAvatar != null && newAvatar.isNotEmpty)
              ? newAvatar
              : item.userAvatar,
        );
      }
      return item;
    }

    _uploadedLinks = _uploadedLinks.map(updateLinkData).toList();
    _savedLinks = _savedLinks.map(updateLinkData).toList();
    _publicLinks = _publicLinks.map(updateLinkData).toList();

    if (updated) {
      notifyListeners();
    }
  }

  // Delete Link
  Future<void> deleteLink(String linkId) async {
    _deletedLinkIds.add(linkId);
    _uploadedLinks.removeWhere((item) => item.id == linkId);
    _savedLinks.removeWhere((item) => item.id == linkId);
    _publicLinks.removeWhere((item) => item.id == linkId);
    _watchHistoryLinks.removeWhere((item) => item.id == linkId);
    notifyListeners();

    await WatchHistoryService.deleteEntry(linkId);
    try {
      await _api.deleteLink(linkId);
    } catch (e) {
      debugPrint('deleteLink error: $e');
    }
    if (_currentUserId.isNotEmpty) {
      try {
        await _api.deleteWatchHistoryItem(linkId);
      } catch (_) {}
    }
  }

  Future<void> deleteWatchHistoryEntry(String linkId) async {
    _watchHistoryLinks.removeWhere((item) => item.id == linkId);
    notifyListeners();

    await WatchHistoryService.deleteEntry(linkId);
    if (_currentUserId.isNotEmpty) {
      try {
        await _api.deleteWatchHistoryItem(linkId);
      } catch (_) {}
    }
  }

  void recordVideoPlay(String linkId, {LinkModel? link}) {
    LinkModel? targetLink = link;
    if (targetLink == null) {
      final all = [
        ..._publicLinks,
        ..._savedLinks,
        ..._uploadedLinks,
        ..._watchHistoryLinks
      ];
      final idx = all.indexWhere((l) => l.id == linkId);
      if (idx != -1) targetLink = all[idx];
    }

    if (targetLink != null) {
      _watchHistoryLinks.removeWhere((l) => l.id == targetLink!.id);
      _watchHistoryLinks.insert(0, targetLink);
      notifyListeners();

      WatchHistoryService.record(linkId, link: targetLink);

      if (_currentUserId.isNotEmpty) {
        _api.saveWatchHistory(linkId: linkId, link: targetLink).catchError((_) {});
      }
    }
  }

  Future<void> deleteWatchHistoryItem(String linkId) async {
    _watchHistoryLinks.removeWhere((item) => item.id == linkId);
    notifyListeners();
    await WatchHistoryService.deleteEntry(linkId);
    if (_currentUserId.isNotEmpty) {
      try {
        await _api.deleteWatchHistoryItem(linkId);
      } catch (_) {}
    }
  }

  Future<void> clearWatchHistory() async {
    _watchHistoryLinks.clear();
    notifyListeners();
    await WatchHistoryService.clear();
    if (_currentUserId.isNotEmpty) {
      try {
        await _api.clearWatchHistory();
      } catch (_) {}
    }
  }
}
