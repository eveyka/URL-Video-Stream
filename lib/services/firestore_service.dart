import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/link_model.dart';
import '../models/album_model.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  CollectionReference get _linksRef => _db.collection('saved_links');

  // Add Link to Firestore
  Future<void> addLink(LinkModel link) async {
    await _linksRef.doc(link.id).set(link.toMap());
  }

  // Update Link (upsert — create if not found, update if exists)
  Future<void> updateLink(LinkModel link) async {
    await _linksRef.doc(link.id).set(link.toMap(), SetOptions(merge: true));
  }

  /// Update only video duration field in Firestore
  Future<void> updateVideoDuration(String linkId, String duration) async {
    if (linkId.isEmpty || duration.isEmpty) return;
    try {
      await _linksRef.doc(linkId).set({
        'duration': duration,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('updateVideoDuration Firestore error: $e');
    }
  }

  // ── Public Feed Admin Pinning System ─────────────────────────────────────
  static const String _publicFeedPinsDoc = 'app_settings/public_feed_pins';

  /// Stream of Pinned Public Feed Item IDs (Links or Albums)
  Stream<List<String>> getPinnedPublicFeedItemIdsStream() {
    return _db.doc(_publicFeedPinsDoc).snapshots().map((doc) {
      if (!doc.exists) return <String>[];
      final data = doc.data();
      if (data == null || !data.containsKey('pinnedIds')) return <String>[];
      return List<String>.from(data['pinnedIds'] ?? []);
    });
  }

  /// Toggle Pin status of an item ID (link or album) in Public Feed
  Future<void> togglePinPublicFeedItem(String itemId) async {
    final docRef = _db.doc(_publicFeedPinsDoc);
    final doc = await docRef.get();
    List<String> list = [];
    if (doc.exists && doc.data() != null && doc.data()!['pinnedIds'] != null) {
      list = List<String>.from(doc.data()!['pinnedIds']);
    }
    if (list.contains(itemId)) {
      list.remove(itemId);
    } else {
      list.insert(0, itemId);
    }
    await docRef.set({'pinnedIds': list, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
  }

  /// Update user profile details (userName and userAvatar) across all user's links and albums in Firestore
  Future<void> updateUserDataAcrossFirestore({
    required String userId,
    String? newName,
    String? newAvatar,
  }) async {
    if (userId.isEmpty) return;

    try {
      final Map<String, dynamic> linkUpdates = {};
      if (newName != null && newName.isNotEmpty) {
        linkUpdates['userName'] = newName;
      }
      if (newAvatar != null && newAvatar.isNotEmpty) {
        linkUpdates['userAvatar'] = newAvatar;
      }

      if (linkUpdates.isNotEmpty) {
        final linksQuery = await _linksRef.where('userId', isEqualTo: userId).get();
        if (linksQuery.docs.isNotEmpty) {
          final batch = _db.batch();
          for (final doc in linksQuery.docs) {
            batch.update(doc.reference, linkUpdates);
          }
          await batch.commit();
        }

        final Map<String, dynamic> albumUpdates = {};
        if (newName != null && newName.isNotEmpty) {
          albumUpdates['userName'] = newName;
        }
        if (newAvatar != null && newAvatar.isNotEmpty) {
          albumUpdates['userAvatar'] = newAvatar;
        }

        if (albumUpdates.isNotEmpty) {
          final albumsQuery = await _albumsRef.where('userId', isEqualTo: userId).get();
          if (albumsQuery.docs.isNotEmpty) {
            final albumBatch = _db.batch();
            for (final doc in albumsQuery.docs) {
              albumBatch.update(doc.reference, albumUpdates);
            }
            await albumBatch.commit();
          }
        }
      }
    } catch (e) {
      debugPrint('updateUserDataAcrossFirestore error: $e');
    }
  }

  // Toggle Bookmark / Save Link to user collection
  Future<void> toggleBookmark(String linkId, String userId, bool isCurrentlySaved) async {
    try {
      await _linksRef.doc(linkId).update({
        'savedByUsers': isCurrentlySaved
            ? FieldValue.arrayRemove([userId])
            : FieldValue.arrayUnion([userId]),
      });
    } catch (e) {
      // Ignore if offline/demo
    }
  }

  // Delete Link
  // ── Firestore Watch History ────────────────────────────────────────────────

  /// Record/Save watch history entry directly to Firestore under `users/{userId}/watch_history/{linkId}`
  Future<void> saveWatchHistoryToFirestore(String userId, LinkModel link) async {
    if (userId.isEmpty) return;
    try {
      final docRef = _db
          .collection('users')
          .doc(userId)
          .collection('watch_history')
          .doc(link.id);

      final Map<String, dynamic> map = link.toMap();
      map['watchedAt'] = FieldValue.serverTimestamp();
      await docRef.set(map, SetOptions(merge: true));
    } catch (e) {
      debugPrint('saveWatchHistoryToFirestore error: $e');
    }
  }

  /// Stream user watch history directly from Firestore (most recently watched 1st at top)
  Stream<List<LinkModel>> getUserWatchHistoryStream(String userId) {
    if (userId.isEmpty) return Stream.value([]);
    return _db
        .collection('users')
        .doc(userId)
        .collection('watch_history')
        .snapshots()
        .map((snapshot) {
      final listWithTime = snapshot.docs.map((doc) {
        final data = doc.data();
        final link = LinkModel.fromMap(data, doc.id);

        DateTime time = link.createdAt;
        if (data['watchedAt'] is Timestamp) {
          time = (data['watchedAt'] as Timestamp).toDate();
        } else if (data['watchedAt'] is String) {
          time = DateTime.tryParse(data['watchedAt']) ?? link.createdAt;
        } else if (data['updatedAt'] is Timestamp) {
          time = (data['updatedAt'] as Timestamp).toDate();
        }
        return MapEntry(link, time);
      }).toList();

      listWithTime.sort((a, b) => b.value.compareTo(a.value));
      return listWithTime.map((e) => e.key).toList();
    });
  }

  /// Delete a single watch history entry from Firestore
  Future<void> deleteWatchHistoryItemFromFirestore(String userId, String linkId) async {
    if (userId.isEmpty) return;
    try {
      await _db
          .collection('users')
          .doc(userId)
          .collection('watch_history')
          .doc(linkId)
          .delete();
    } catch (e) {
      debugPrint('deleteWatchHistoryItemFromFirestore error: $e');
    }
  }

  /// Clear all watch history from Firestore for a user
  Future<void> clearWatchHistoryInFirestore(String userId) async {
    if (userId.isEmpty) return;
    try {
      final snapshot = await _db
          .collection('users')
          .doc(userId)
          .collection('watch_history')
          .get();
      final batch = _db.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      debugPrint('clearWatchHistoryInFirestore error: $e');
    }
  }

  Future<void> deleteLink(String linkId) async {
    await _linksRef.doc(linkId).delete();
  }

  // Increment view count - DISABLED per user request
  Future<void> incrementViews(String linkId) async {
    return;
  }

  // Stream Public Links for Home Screen
  Stream<List<LinkModel>> getPublicLinksStream() {
    return _linksRef
        .where('isPublic', isEqualTo: true)
        .limit(50)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Stream User Uploaded Links
  Stream<List<LinkModel>> getUserUploadedLinksStream(String userId) {
    return _linksRef
        .where('userId', isEqualTo: userId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Stream User Bookmarked/Saved Links
  Stream<List<LinkModel>> getUserSavedLinksStream(String userId) {
    return _linksRef
        .where('savedByUsers', arrayContains: userId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Stream Links belonging to a specific Album (for album visitors/buyers)
  Stream<List<LinkModel>> getAlbumLinksStream(String albumId) {
    return _linksRef
        .where('albumId', isEqualTo: albumId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  // Update albumId on Link document
  Future<void> updateLinkAlbumId(
      String linkId, String albumId, String albumName) async {
    try {
      await _linksRef.doc(linkId).update({
        'albumId': albumId,
        'albumName': albumName,
      });
    } catch (e) {
      debugPrint('updateLinkAlbumId error: $e');
    }
  }

  /// Fetch all sub-albums at ALL nested levels recursively from Firestore
  Future<List<AlbumModel>> fetchAllSubAlbumsRecursive(AlbumModel root) async {
    final Set<String> visited = {root.id};
    final List<AlbumModel> allSubAlbums = [];
    final List<AlbumModel> queue = [root];

    int idx = 0;
    while (idx < queue.length) {
      final current = queue[idx];
      final directSubs = await fetchSubAlbumsForParent(current);
      for (final sub in directSubs) {
        if (!visited.contains(sub.id)) {
          visited.add(sub.id);
          allSubAlbums.add(sub);
          queue.add(sub);
        }
      }
      idx++;
    }
    return allSubAlbums;
  }

  // Ultra-Fast Parallel Fetch Links for an Album and all its nested sub-albums
  Future<List<LinkModel>> getLinksForAlbum(AlbumModel album) async {
    final Set<String> seen = {};
    final List<LinkModel> results = [];

    try {
      // 1. Immediately start root album query & sub-album discovery in parallel!
      final rootQueryFuture = _linksRef.where('albumId', isEqualTo: album.id).limit(100).get();
      final subAlbumsFuture = fetchAllSubAlbumsRecursive(album);

      final futures = <Future<QuerySnapshot>>[rootQueryFuture];
      if (album.linkIds.isNotEmpty) {
        for (var i = 0; i < album.linkIds.length && i < 30; i += 10) {
          final chunk = album.linkIds.sublist(i, i + 10 > album.linkIds.length ? album.linkIds.length : i + 10);
          futures.add(_linksRef.where(FieldPath.documentId, whereIn: chunk).get());
        }
      }

      final rootSnaps = await Future.wait(futures);
      for (final snap in rootSnaps) {
        for (final doc in snap.docs) {
          if (!seen.contains(doc.id)) {
            seen.add(doc.id);
            results.add(LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
          }
        }
      }

      // 2. Fetch sub-album links in parallel background
      final allSubAlbums = await subAlbumsFuture;
      if (allSubAlbums.isNotEmpty) {
        final subFutures = <Future<QuerySnapshot>>[];
        for (final target in allSubAlbums) {
          subFutures.add(_linksRef.where('albumId', isEqualTo: target.id).limit(50).get());
        }
        final subSnaps = await Future.wait(subFutures);
        for (final snap in subSnaps) {
          for (final doc in snap.docs) {
            if (!seen.contains(doc.id)) {
              seen.add(doc.id);
              results.add(LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
            }
          }
        }
      }

      results.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } catch (e) {
      debugPrint('getLinksForAlbum error: $e');
    }
    return results;
  }

  CollectionReference get _albumsRef => _db.collection('albums');

  // ── Albums ───────────────────────────────────────────────────────────────

  // Add Album to Firestore
  Future<void> addAlbum(AlbumModel album) async {
    try {
      await _albumsRef.doc(album.id).set(album.toMap());
    } catch (e) {
      debugPrint('addAlbum error: $e');
    }
  }

  // Update Album
  Future<void> updateAlbum(AlbumModel album) async {
    try {
      await _albumsRef.doc(album.id).update(album.toMap());
    } catch (e) {
      debugPrint('updateAlbum error: $e');
    }
  }

  // Delete Album
  Future<void> deleteAlbum(String albumId) async {
    try {
      await _albumsRef.doc(albumId).delete();
    } catch (e) {
      debugPrint('deleteAlbum error: $e');
    }
  }

  /// Atomically propagates count changes (deltaVideos, deltaPhotos, deltaSubAlbums)
  /// up the parent album hierarchy to all ancestor albums.
  Future<void> propagateAlbumCountDeltas(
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

    while (currId != null && currId.trim().isNotEmpty && !visited.contains(currId)) {
      visited.add(currId);
      try {
        final docRef = _albumsRef.doc(currId);
        final docSnap = await docRef.get();
        if (!docSnap.exists) break;

        final data = docSnap.data() as Map<String, dynamic>?;
        if (data == null) break;

        final Map<String, dynamic> updates = {};
        if (deltaVideos != 0) {
          updates['videoCount'] = FieldValue.increment(deltaVideos);
        }
        if (deltaPhotos != 0) {
          updates['photoCount'] = FieldValue.increment(deltaPhotos);
        }
        if (deltaSubAlbums != 0) {
          if (currId == startAlbumId && includeStartSubAlbumDelta) {
            updates['subAlbumCount'] = FieldValue.increment(deltaSubAlbums);
          } else if (currId != startAlbumId) {
            updates['subAlbumCount'] = FieldValue.increment(deltaSubAlbums);
          }
        }

        if (updates.isNotEmpty) {
          await docRef.update(updates);
        }

        currId = data['parentAlbumId'] as String?;
      } catch (e) {
        debugPrint('propagateAlbumCountDeltas error for $currId: $e');
        break;
      }
    }
  }

  // Stream User Created Albums
  Stream<List<AlbumModel>> getUserAlbumsStream(String userId) {
    return _albumsRef
        .where('userId', isEqualTo: userId)
        .limit(100)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return AlbumModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final orderCompare = a.sortOrder.compareTo(b.sortOrder);
        if (orderCompare != 0) return orderCompare;
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    });
  }

  // Stream Public Albums & Sub-Albums (includes public albums + sub-albums for folder preview)
  Stream<List<AlbumModel>> getPublicAlbumsStream() {
    return _albumsRef
        .where('isPublic', isEqualTo: true)
        .limit(100)
        .snapshots().map((snapshot) {
      final list = snapshot.docs
          .map((doc) => AlbumModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .where((a) => a.isPublic || (a.parentAlbumId != null && a.parentAlbumId!.trim().isNotEmpty))
          .toList();
      list.sort((a, b) {
        final orderCompare = a.sortOrder.compareTo(b.sortOrder);
        if (orderCompare != 0) return orderCompare;
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    });
  }

  /// Fetch all sub-albums for a given parent album directly from Firestore
  Future<List<AlbumModel>> fetchSubAlbumsForParent(AlbumModel parent) async {
    final Set<String> seenIds = {};
    final List<AlbumModel> list = [];

    // Query 1: parentAlbumId == parent.id
    try {
      final snap1 = await _albumsRef.where('parentAlbumId', isEqualTo: parent.id).get();
      for (final doc in snap1.docs) {
        if (!seenIds.contains(doc.id)) {
          seenIds.add(doc.id);
          list.add(AlbumModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
    } catch (_) {}

    // Query 2: docId in parent.subAlbumIds
    if (parent.subAlbumIds.isNotEmpty) {
      for (final subId in parent.subAlbumIds) {
        if (!seenIds.contains(subId)) {
          try {
            final doc = await _albumsRef.doc(subId).get();
            if (doc.exists && doc.data() != null) {
              seenIds.add(doc.id);
              list.add(AlbumModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
            }
          } catch (_) {}
        }
      }
    }

    list.sort((a, b) {
      final orderCompare = a.sortOrder.compareTo(b.sortOrder);
      if (orderCompare != 0) return orderCompare;
      return b.createdAt.compareTo(a.createdAt);
    });

    return list;
  }

  // Stream Albums Purchased by User (Includes Private Albums if Purchased!)
  Stream<List<AlbumModel>> getPurchasedAlbumsStream(String userId) {
    if (userId.isEmpty) return Stream.value([]);
    return _albumsRef
        .where('purchasedUserIds', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      final list = snapshot.docs.map((doc) {
        return AlbumModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      list.sort((a, b) {
        final orderCompare = a.sortOrder.compareTo(b.sortOrder);
        if (orderCompare != 0) return orderCompare;
        return b.createdAt.compareTo(a.createdAt);
      });
      return list;
    });
  }

  /// Bulk update album display sort order sequence
  Future<void> updateAlbumsSequence(List<Map<String, dynamic>> orderMapList) async {
    final batch = _db.batch();
    for (final item in orderMapList) {
      final docId = item['id'] as String;
      final sortOrder = item['sortOrder'] as int;
      batch.update(_albumsRef.doc(docId), {'sortOrder': sortOrder});
    }
    await batch.commit();
  }

  // ── Watch History ────────────────────────────────────────────────────────

  CollectionReference _historyRef(String userId) =>
      _db.collection('users').doc(userId).collection('watchHistory');

  /// Save a watch entry to Firestore (upsert by linkId — updates watchedAt & metadata)
  Future<void> saveWatchEntry(String userId, String linkId, {LinkModel? link}) async {
    try {
      final Map<String, dynamic> data = {
        'linkId': linkId,
        'watchedAt': FieldValue.serverTimestamp(),
      };
      if (link != null) {
        data['title'] = link.title;
        data['thumbnailUrl'] = link.thumbnailUrl;
        data['originalUrl'] = link.originalUrl;
        data['extractedMp4Url'] = link.extractedMp4Url;
        data['category'] = link.category;
        data['isPortrait'] = link.isPortrait;
      }
      await _historyRef(userId).doc(linkId).set(data, SetOptions(merge: true));
    } catch (e) {
      debugPrint('saveWatchEntry error: $e');
    }
  }

  /// Load watch history — sorted by most recent, deduped by linkId (one doc per link)
  Future<List<Map<String, dynamic>>> loadWatchHistory(String userId) async {
    try {
      final snap = await _historyRef(userId)
          .orderBy('watchedAt', descending: true)
          .limit(200)
          .get();
      return snap.docs
          .map((d) => d.data() as Map<String, dynamic>)
          .toList();
    } catch (e) {
      debugPrint('loadWatchHistory error: $e');
      return [];
    }
  }

  /// Clear all watch history from Firestore for the user
  Future<void> clearWatchHistory(String userId) async {
    try {
      final snap = await _historyRef(userId).get();
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    } catch (e) {
      debugPrint('clearWatchHistory error: $e');
    }
  }

  // ── Feedbacks & Issue Reports ─────────────────────────────────────────────

  CollectionReference get _feedbacksRef => _db.collection('feedbacks');

  /// Submit a user feedback or issue report
  Future<void> submitFeedback({
    required String category,
    required String message,
    String? contactEmail,
    String? userId,
    String? userEmail,
    String? userName,
    String? screenshotUrl,
  }) async {
    try {
      final docRef = _feedbacksRef.doc();
      await docRef.set({
        'id': docRef.id,
        'category': category,
        'message': message,
        'contactEmail': contactEmail ?? '',
        'userId': userId ?? '',
        'userEmail': userEmail ?? '',
        'userName': userName ?? '',
        'screenshotUrl': screenshotUrl ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'status': 'Pending',
      });
    } catch (e) {
      debugPrint('submitFeedback error: $e');
      rethrow;
    }
  }

  /// Stream all user feedbacks for Admin (sorted by createdAt descending)
  Stream<List<Map<String, dynamic>>> getFeedbacksStream() {
    return _feedbacksRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
      list.sort((a, b) {
        final tA = a['createdAt'] as Timestamp?;
        final tB = b['createdAt'] as Timestamp?;
        if (tA == null && tB == null) return 0;
        if (tA == null) return -1;
        if (tB == null) return 1;
        return tB.compareTo(tA);
      });
      return list;
    });
  }

  /// Update feedback status ('Pending', 'Resolved', etc.)
  Future<void> updateFeedbackStatus(String feedbackId, String status) async {
    try {
      await _feedbacksRef.doc(feedbackId).update({'status': status});
    } catch (e) {
      debugPrint('updateFeedbackStatus error: $e');
    }
  }

  /// Delete feedback
  Future<void> deleteFeedback(String feedbackId) async {
    try {
      await _feedbacksRef.doc(feedbackId).delete();
    } catch (e) {
      debugPrint('deleteFeedback error: $e');
    }
  }

  // ── Failed Playback Reports ───────────────────────────────────────────────

  CollectionReference get _failedPlaybackRef => _db.collection('failed_playback_reports');

  /// Report a video playback error automatically to Admin
  Future<void> reportFailedPlayback({
    required String url,
    required String errorMessage,
    String? domain,
    String? linkTitle,
    String? userId,
    String? userName,
    String? userEmail,
  }) async {
    try {
      final docRef = _failedPlaybackRef.doc();
      String cleanDomain = domain ?? '';
      if (cleanDomain.isEmpty && url.isNotEmpty) {
        try {
          cleanDomain = Uri.parse(url).host;
        } catch (_) {}
      }

      await docRef.set({
        'id': docRef.id,
        'url': url,
        'domain': cleanDomain.isNotEmpty ? cleanDomain : 'Unknown Domain',
        'linkTitle': linkTitle ?? 'Untitled Video',
        'errorMessage': errorMessage,
        'userId': userId ?? '',
        'userName': userName ?? 'Guest / Anonymous',
        'userEmail': userEmail ?? '',
        'status': 'Unresolved',
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('reportFailedPlayback error: $e');
    }
  }

  /// Stream all failed playback reports for Admin (sorted by createdAt descending)
  Stream<List<Map<String, dynamic>>> getFailedPlaybackReportsStream() {
    return _failedPlaybackRef.snapshots().map((snapshot) {
      final list = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return data;
      }).toList();
      list.sort((a, b) {
        final tA = a['createdAt'] as Timestamp?;
        final tB = b['createdAt'] as Timestamp?;
        if (tA == null && tB == null) return 0;
        if (tA == null) return -1;
        if (tB == null) return 1;
        return tB.compareTo(tA);
      });
      return list;
    });
  }

  /// Update failed playback status ('Unresolved', 'Resolved')
  Future<void> updateFailedPlaybackStatus(String reportId, String status) async {
    try {
      await _failedPlaybackRef.doc(reportId).update({'status': status});
    } catch (e) {
      debugPrint('updateFailedPlaybackStatus error: $e');
    }
  }

  /// Delete a failed playback report
  Future<void> deleteFailedPlaybackReport(String reportId) async {
    try {
      await _failedPlaybackRef.doc(reportId).delete();
    } catch (e) {
      debugPrint('deleteFailedPlaybackReport error: $e');
    }
  }

  /// Query Firestore for links matching originalUrl or extractedMp4Url
  Future<List<LinkModel>> findLinksByUrl(String url) async {
    if (url.trim().isEmpty) return [];
    final List<LinkModel> results = [];
    final Set<String> seenIds = {};

    try {
      final snapOrig = await _linksRef.where('originalUrl', isEqualTo: url.trim()).limit(5).get();
      for (final doc in snapOrig.docs) {
        if (!seenIds.contains(doc.id)) {
          seenIds.add(doc.id);
          results.add(LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
        }
      }

      final snapMp4 = await _linksRef.where('extractedMp4Url', isEqualTo: url.trim()).limit(5).get();
      for (final doc in snapMp4.docs) {
        if (!seenIds.contains(doc.id)) {
          seenIds.add(doc.id);
          results.add(LinkModel.fromMap(doc.data() as Map<String, dynamic>, doc.id));
        }
      }
    } catch (e) {
      debugPrint('findLinksByUrl error: $e');
    }

    return results;
  }
}




