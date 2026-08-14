import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/link_model.dart';

/// A single watch history entry — linkId + metadata + timestamp + position
class WatchEntry {
  final String linkId;
  final DateTime watchedAt;
  final String title;
  final String thumbnailUrl;
  final String originalUrl;
  final String extractedMp4Url;
  final String category;
  final bool isPortrait;
  final int positionMs;
  final int totalDurationMs;

  WatchEntry({
    required this.linkId,
    required this.watchedAt,
    this.title = '',
    this.thumbnailUrl = '',
    this.originalUrl = '',
    this.extractedMp4Url = '',
    this.category = 'General',
    this.isPortrait = false,
    this.positionMs = 0,
    this.totalDurationMs = 0,
  });

  double get watchProgressPercentage {
    if (totalDurationMs <= 0 || positionMs <= 0) return 0.0;
    return ((positionMs / totalDurationMs) * 100.0).clamp(0.0, 100.0);
  }

  Map<String, dynamic> toJson() => {
        'linkId': linkId,
        'watchedAt': watchedAt.toIso8601String(),
        'title': title,
        'thumbnailUrl': thumbnailUrl,
        'originalUrl': originalUrl,
        'extractedMp4Url': extractedMp4Url,
        'category': category,
        'isPortrait': isPortrait,
        'positionMs': positionMs,
        'totalDurationMs': totalDurationMs,
      };

  factory WatchEntry.fromJson(Map<String, dynamic> json) => WatchEntry(
        linkId: json['linkId'] as String? ?? '',
        watchedAt: json['watchedAt'] != null
            ? DateTime.tryParse(json['watchedAt'] as String) ?? DateTime.now()
            : DateTime.now(),
        title: json['title'] as String? ?? '',
        thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
        originalUrl: json['originalUrl'] as String? ?? '',
        extractedMp4Url: json['extractedMp4Url'] as String? ?? '',
        category: json['category'] as String? ?? 'General',
        isPortrait: json['isPortrait'] as bool? ?? false,
        positionMs: json['positionMs'] as int? ?? 0,
        totalDurationMs: json['totalDurationMs'] as int? ?? 0,
      );

  LinkModel toLinkModel() {
    return LinkModel(
      id: linkId,
      userId: '',
      title: title.isNotEmpty ? title : 'Saved Video',
      originalUrl: originalUrl,
      extractedMp4Url: extractedMp4Url,
      thumbnailUrl: thumbnailUrl,
      category: category.isNotEmpty ? category : 'General',
      isPortrait: isPortrait,
      createdAt: watchedAt,
    );
  }
}

/// Stores and retrieves watch history locally via SharedPreferences
class WatchHistoryService {
  static const _key = 'watch_history_v1';
  static const _maxEntries = 200; // keep last 200 entries total

  // Synchronous in-memory RAM cache
  static final Map<String, WatchEntry> _memoryCache = {};
  static bool _hasLoadedFromPrefs = false;

  static void _updateCache(WatchEntry entry) {
    if (entry.linkId.isNotEmpty) {
      _memoryCache[entry.linkId] = entry;
    }
    if (entry.originalUrl.isNotEmpty) {
      _memoryCache[entry.originalUrl] = entry;
    }
  }

  /// Synchronously get cached entry from memory
  static WatchEntry? getCachedEntry(String linkId, {String? originalUrl}) {
    if (linkId.isNotEmpty && _memoryCache.containsKey(linkId)) {
      return _memoryCache[linkId];
    }
    if (originalUrl != null && originalUrl.isNotEmpty && _memoryCache.containsKey(originalUrl)) {
      return _memoryCache[originalUrl];
    }
    return null;
  }

  /// Save exact video watch position and total duration in milliseconds
  static Future<void> savePosition(String linkId, int positionMs, {int totalDurationMs = 0, LinkModel? link}) async {
    if (linkId.isEmpty) return;

    final cached = getCachedEntry(linkId, originalUrl: link?.originalUrl);
    final quickEntry = WatchEntry(
      linkId: cached?.linkId.isNotEmpty == true ? cached!.linkId : linkId,
      watchedAt: DateTime.now(),
      title: link?.title.isNotEmpty == true ? link!.title : (cached?.title ?? ''),
      thumbnailUrl: link?.thumbnailUrl.isNotEmpty == true ? link!.thumbnailUrl : (cached?.thumbnailUrl ?? ''),
      originalUrl: link?.originalUrl.isNotEmpty == true ? link!.originalUrl : (cached?.originalUrl ?? ''),
      extractedMp4Url: (link?.extractedMp4Url != null && link!.extractedMp4Url!.isNotEmpty) ? link.extractedMp4Url! : (cached?.extractedMp4Url ?? ''),
      category: cached?.category ?? link?.category ?? 'General',
      isPortrait: cached?.isPortrait ?? link?.isPortrait ?? false,
      positionMs: positionMs,
      totalDurationMs: totalDurationMs > 0 ? totalDurationMs : (cached?.totalDurationMs ?? 0),
    );
    _updateCache(quickEntry);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final List<WatchEntry> entries = raw != null
        ? (jsonDecode(raw) as List)
            .map((e) => WatchEntry.fromJson(e as Map<String, dynamic>))
            .toList()
        : [];

    final existingIdx = entries.indexWhere((e) => e.linkId == linkId || (link != null && link.originalUrl.isNotEmpty && e.originalUrl == link.originalUrl));
    WatchEntry newEntry;

    if (existingIdx != -1) {
      final existing = entries[existingIdx];
      final newExtracted = (link != null && link.extractedMp4Url != null && link.extractedMp4Url!.isNotEmpty)
          ? link.extractedMp4Url!
          : existing.extractedMp4Url;
      final newTitle = (link != null && link.title.isNotEmpty) ? link.title : existing.title;
      final newThumb = (link != null && link.thumbnailUrl.isNotEmpty) ? link.thumbnailUrl : existing.thumbnailUrl;
      final newOrig = (link != null && link.originalUrl.isNotEmpty) ? link.originalUrl : existing.originalUrl;
      final finalDuration = totalDurationMs > 0 ? totalDurationMs : existing.totalDurationMs;

      newEntry = WatchEntry(
        linkId: existing.linkId.isNotEmpty ? existing.linkId : linkId,
        watchedAt: DateTime.now(),
        title: newTitle,
        thumbnailUrl: newThumb,
        originalUrl: newOrig,
        extractedMp4Url: newExtracted,
        category: existing.category,
        isPortrait: existing.isPortrait,
        positionMs: positionMs,
        totalDurationMs: finalDuration,
      );
      entries.removeAt(existingIdx);
    } else {
      newEntry = WatchEntry(
        linkId: linkId,
        watchedAt: DateTime.now(),
        title: link?.title ?? '',
        thumbnailUrl: link?.thumbnailUrl ?? '',
        originalUrl: link?.originalUrl ?? '',
        extractedMp4Url: link?.extractedMp4Url ?? '',
        category: link?.category ?? 'General',
        isPortrait: link?.isPortrait ?? false,
        positionMs: positionMs,
        totalDurationMs: totalDurationMs,
      );
    }

    entries.insert(0, newEntry);
    _updateCache(newEntry);

    final trimmed = entries.take(_maxEntries).toList();
    await prefs.setString(_key, jsonEncode(trimmed.map((e) => e.toJson()).toList()));
  }

  /// Get last saved watch position in milliseconds
  static Future<int> getSavedPositionMs(String linkId, {String? originalUrl}) async {
    final cached = getCachedEntry(linkId, originalUrl: originalUrl);
    if (cached != null) return cached.positionMs;
    final entries = await loadAll();
    for (final entry in entries) {
      if ((linkId.isNotEmpty && entry.linkId == linkId) ||
          (originalUrl != null && originalUrl.isNotEmpty && entry.originalUrl == originalUrl)) {
        return entry.positionMs;
      }
    }
    return 0;
  }

  /// Record a video play with optional LinkModel metadata
  static Future<void> record(String linkId, {LinkModel? link}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final List<WatchEntry> entries = raw != null
        ? (jsonDecode(raw) as List)
            .map((e) => WatchEntry.fromJson(e as Map<String, dynamic>))
            .toList()
        : [];

    entries.removeWhere((e) => e.linkId == linkId);

    final entry = WatchEntry(
      linkId: linkId,
      watchedAt: DateTime.now(),
      title: link?.title ?? '',
      thumbnailUrl: link?.thumbnailUrl ?? '',
      originalUrl: link?.originalUrl ?? '',
      extractedMp4Url: link?.extractedMp4Url ?? '',
      category: link?.category ?? 'General',
      isPortrait: link?.isPortrait ?? false,
    );

    entries.insert(0, entry);
    _updateCache(entry);

    final trimmed = entries.take(_maxEntries).toList();
    await prefs.setString(
      _key,
      jsonEncode(trimmed.map((e) => e.toJson()).toList()),
    );
  }

  /// Load all raw entries — most recent first
  static Future<List<WatchEntry>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    final list = (jsonDecode(raw) as List)
        .map((e) => WatchEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    for (final item in list) {
      _updateCache(item);
    }
    _hasLoadedFromPrefs = true;
    return list;
  }

  /// Load deduplicated entries — each linkId appears only ONCE (most recent watch)
  static Future<List<WatchEntry>> loadDeduped() async {
    final all = await loadAll();
    final seen = <String>{};
    final result = <WatchEntry>[];
    for (final entry in all) {
      if (seen.add(entry.linkId)) {
        result.add(entry);
      }
    }
    return result;
  }

  /// Delete a single entry from local watch history and memory cache
  static Future<void> deleteEntry(String linkId, {String? originalUrl}) async {
    if (linkId.isNotEmpty) {
      _memoryCache.remove(linkId);
    }
    if (originalUrl != null && originalUrl.isNotEmpty) {
      _memoryCache.remove(originalUrl);
    }

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return;

    final List<WatchEntry> entries = (jsonDecode(raw) as List)
        .map((e) => WatchEntry.fromJson(e as Map<String, dynamic>))
        .toList();

    entries.removeWhere((e) =>
        (linkId.isNotEmpty && e.linkId == linkId) ||
        (originalUrl != null && originalUrl.isNotEmpty && e.originalUrl == originalUrl));

    await prefs.setString(_key, jsonEncode(entries.map((e) => e.toJson()).toList()));
  }

  /// Update an existing watch history entry's metadata (title, thumbnail, category)
  static Future<void> updateEntryLink(LinkModel updatedLink) async {
    if (updatedLink.id.isEmpty) return;

    final cached = getCachedEntry(updatedLink.id, originalUrl: updatedLink.originalUrl);
    final updatedEntry = WatchEntry(
      linkId: updatedLink.id,
      watchedAt: cached?.watchedAt ?? DateTime.now(),
      title: updatedLink.title,
      thumbnailUrl: updatedLink.thumbnailUrl,
      originalUrl: updatedLink.originalUrl,
      extractedMp4Url: (updatedLink.extractedMp4Url != null && updatedLink.extractedMp4Url!.isNotEmpty)
          ? updatedLink.extractedMp4Url!
          : (cached?.extractedMp4Url ?? ''),
      category: updatedLink.category,
      isPortrait: updatedLink.isPortrait,
      positionMs: cached?.positionMs ?? 0,
      totalDurationMs: cached?.totalDurationMs ?? 0,
    );
    _updateCache(updatedEntry);

    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw != null) {
      final List<WatchEntry> entries = (jsonDecode(raw) as List)
          .map((e) => WatchEntry.fromJson(e as Map<String, dynamic>))
          .toList();

      final idx = entries.indexWhere((e) =>
          (e.linkId.isNotEmpty && e.linkId == updatedLink.id) ||
          (updatedLink.originalUrl.isNotEmpty && e.originalUrl == updatedLink.originalUrl));
      if (idx != -1) {
        entries[idx] = updatedEntry;
        await prefs.setString(_key, jsonEncode(entries.map((e) => e.toJson()).toList()));
      }
    }
  }

  /// Clear all history
  static Future<void> clear() async {
    _memoryCache.clear();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
