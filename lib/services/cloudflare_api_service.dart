import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import '../models/album_model.dart';
import '../models/channel_model.dart';
import '../models/coupon_model.dart';
import '../models/link_model.dart';
import '../models/user_model.dart';
import '../models/wallet_model.dart';
import '../utils/constants.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class CloudflareApiService {
  CloudflareApiService._();
  static final CloudflareApiService instance = CloudflareApiService._();

  static const _tokenKey = 'cf_jwt_token_v1';
  static const _userKey = 'cf_user_json_v1';
  static const _guestIdKey = 'cf_guest_uid_v1';
  static const Duration _defaultTimeout = Duration(seconds: 20);

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  String? _cachedToken;
  UserModel? _cachedUser;

  String get _baseUrl =>
      AppConstants.cloudflareWorkerUrl.replaceAll(RegExp(r'/+$'), '');

  Future<String?> getToken() async {
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken;
    }
    try {
      _cachedToken = await _storage.read(key: _tokenKey);
    } catch (e) {
      debugPrint('SecureStorage read token error: $e');
    }
    return _cachedToken;
  }

  Future<UserModel?> getCachedUser() async {
    if (_cachedUser != null) return _cachedUser;
    try {
      final raw = await _storage.read(key: _userKey);
      if (raw != null && raw.isNotEmpty) {
        _cachedUser = UserModel.fromMap(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (e) {
      debugPrint('SecureStorage read user error: $e');
    }
    return _cachedUser;
  }

  Future<void> saveSession(String token, UserModel user) async {
    _cachedToken = token;
    _cachedUser = user;
    try {
      await _storage.write(key: _tokenKey, value: token);
      await _storage.write(key: _userKey, value: jsonEncode(user.toMap()));
      if (user.isGuest && user.uid.startsWith('guest_')) {
        await _storage.write(key: _guestIdKey, value: user.uid);
      }
    } catch (e) {
      debugPrint('SecureStorage saveSession error: $e');
    }
  }

  Future<String?> getSavedGuestId() async {
    try {
      return await _storage.read(key: _guestIdKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() async {
    _cachedToken = null;
    _cachedUser = null;
    try {
      await _storage.delete(key: _tokenKey);
      await _storage.delete(key: _userKey);
    } catch (e) {
      debugPrint('SecureStorage clearSession error: $e');
    }
  }

  Future<Map<String, String>> _headers({bool jsonBody = true}) async {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    final token = await getToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.parse('$_baseUrl$path');
    if (query == null || query.isEmpty) return base;
    return base.replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Duration timeout = _defaultTimeout,
  }) async {
    final headers = await _headers(jsonBody: body != null);
    final uri = _uri(path, query);

    late http.Response response;
    final encodedBody = body != null ? jsonEncode(body) : null;

    switch (method) {
      case 'GET':
        response = await http.get(uri, headers: headers).timeout(timeout);
        break;
      case 'POST':
        response = await http
            .post(uri, headers: headers, body: encodedBody)
            .timeout(timeout);
        break;
      case 'PUT':
        response = await http
            .put(uri, headers: headers, body: encodedBody)
            .timeout(timeout);
        break;
      case 'PATCH':
        response = await http
            .patch(uri, headers: headers, body: encodedBody)
            .timeout(timeout);
        break;
      case 'DELETE':
        response = await http
            .delete(uri, headers: headers, body: encodedBody)
            .timeout(timeout);
        break;
      default:
        throw ApiException('Unsupported HTTP method: $method');
    }

    Map<String, dynamic> data = {};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          data = decoded;
        }
      } catch (_) {}
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final msg = data['error']?.toString() ??
          data['message']?.toString() ??
          'Request failed (${response.statusCode})';
      throw ApiException(msg, statusCode: response.statusCode);
    }

    if (data['success'] == false) {
      throw ApiException(
        data['error']?.toString() ??
            data['message']?.toString() ??
            'Operation failed',
        statusCode: response.statusCode,
      );
    }

    return data;
  }

  // ── Auth ───────────────────────────────────────────────────────────────────

  Future<({String token, UserModel user})> signInWithGoogleIdToken(
      String idToken) async {
    final data = await _request('POST', '/api/auth/google', body: {
      'idToken': idToken,
    });
    final token = data['token']?.toString() ?? '';
    final user = UserModel.fromMap(
        Map<String, dynamic>.from(data['user'] as Map? ?? {}));
    if (token.isEmpty || user.uid.isEmpty) {
      throw ApiException('Invalid auth response from server');
    }
    await saveSession(token, user);
    return (token: token, user: user);
  }

  Future<({String token, UserModel user})> signInAsGuest({
    String? guestId,
    String? displayName,
  }) async {
    final savedGuestId = guestId ?? await getSavedGuestId();
    final data = await _request('POST', '/api/auth/guest', body: {
      if (savedGuestId != null && savedGuestId.isNotEmpty) 'guestId': savedGuestId,
      if (displayName != null && displayName.isNotEmpty) 'displayName': displayName,
    });
    final token = data['token']?.toString() ?? '';
    final user = UserModel.fromMap(
        Map<String, dynamic>.from(data['user'] as Map? ?? {}));
    if (token.isEmpty || user.uid.isEmpty) {
      throw ApiException('Invalid guest auth response from server');
    }
    await saveSession(token, user);
    return (token: token, user: user);
  }

  Future<UserModel> getMe() async {
    final data = await _request('GET', '/api/auth/me');
    final user = UserModel.fromMap(
        Map<String, dynamic>.from(data['user'] as Map? ?? {}));
    final token = await getToken();
    if (token != null) {
      await saveSession(token, user);
    }
    return user;
  }

  Future<UserModel> updateMe({
    String? displayName,
    String? photoUrl,
    List<String>? pinnedTvChannels,
    List<String>? pinnedHomeChannels,
  }) async {
    final data = await _request('PATCH', '/api/auth/me', body: {
      if (displayName != null) 'displayName': displayName,
      if (photoUrl != null) 'photoUrl': photoUrl,
      if (pinnedTvChannels != null) 'pinnedTvChannels': pinnedTvChannels,
      if (pinnedHomeChannels != null) 'pinnedHomeChannels': pinnedHomeChannels,
    });
    final user = UserModel.fromMap(
        Map<String, dynamic>.from(data['user'] as Map? ?? {}));
    final token = await getToken();
    if (token != null) {
      await saveSession(token, user);
    }
    return user;
  }

  // ── Links ──────────────────────────────────────────────────────────────────

  Future<List<LinkModel>> fetchLinks({
    String scope = 'public',
    String? albumId,
    String? userId,
    String? url,
    int limit = 50,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'scope': scope,
      'limit': limit.toString(),
      'offset': offset.toString(),
      'albumId': ?(albumId != null && albumId.isNotEmpty ? albumId : null),
      'userId': ?(userId != null && userId.isNotEmpty ? userId : null),
      'url': ?(url != null && url.isNotEmpty ? url : null),
    };
    final data = await _request('GET', '/api/links', query: query);
    final raw = data['links'] as List? ?? const [];
    return raw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return LinkModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<LinkModel> createOrUpsertLink(LinkModel link) async {
    final data = await _request('POST', '/api/links', body: link.toMap());
    final m = Map<String, dynamic>.from(data['link'] as Map);
    return LinkModel.fromMap(m, m['id']?.toString() ?? link.id);
  }

  Future<LinkModel> updateLink(LinkModel link) async {
    final data = await _request(
      'PUT',
      '/api/links/${Uri.encodeComponent(link.id)}',
      body: link.toMap(),
    );
    final m = Map<String, dynamic>.from(data['link'] as Map);
    return LinkModel.fromMap(m, m['id']?.toString() ?? link.id);
  }

  Future<void> deleteLink(String linkId) async {
    await _request('DELETE', '/api/links/${Uri.encodeComponent(linkId)}');
  }

  Future<bool> toggleLinkBookmark(String linkId) async {
    final data = await _request(
      'POST',
      '/api/links/${Uri.encodeComponent(linkId)}/bookmark',
    );
    return data['saved'] == true;
  }

  // ── Albums ─────────────────────────────────────────────────────────────────

  Future<List<AlbumModel>> fetchAlbums({
    String scope = 'public',
    String? parentAlbumId,
    String? userId,
    int limit = 100,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'scope': scope,
      'limit': limit.toString(),
      'offset': offset.toString(),
      'parentAlbumId':
          ?(parentAlbumId != null && parentAlbumId.isNotEmpty ? parentAlbumId : null),
      'userId': ?(userId != null && userId.isNotEmpty ? userId : null),
    };
    final data = await _request('GET', '/api/albums', query: query);
    final raw = data['albums'] as List? ?? const [];
    return raw.map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return AlbumModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<({List<LinkModel> links, List<AlbumModel> subAlbums})> fetchAlbumLinks(
    String albumId, {
    bool recursive = true,
  }) async {
    final data = await _request(
      'GET',
      '/api/albums/${Uri.encodeComponent(albumId)}/links',
      query: {'recursive': recursive ? '1' : '0'},
    );
    final links = (data['links'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return LinkModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
    final subAlbums = (data['subAlbums'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return AlbumModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
    return (links: links, subAlbums: subAlbums);
  }

  Future<AlbumModel> createAlbum(AlbumModel album) async {
    final data = await _request('POST', '/api/albums', body: album.toMap());
    final m = Map<String, dynamic>.from(data['album'] as Map);
    return AlbumModel.fromMap(m, m['id']?.toString() ?? album.id);
  }

  Future<AlbumModel> updateAlbum(AlbumModel album) async {
    final data = await _request(
      'PUT',
      '/api/albums/${Uri.encodeComponent(album.id)}',
      body: album.toMap(),
    );
    final m = Map<String, dynamic>.from(data['album'] as Map);
    return AlbumModel.fromMap(m, m['id']?.toString() ?? album.id);
  }

  Future<void> deleteAlbum(String albumId) async {
    await _request('DELETE', '/api/albums/${Uri.encodeComponent(albumId)}');
  }

  Future<void> reorderAlbums(List<Map<String, dynamic>> orderList) async {
    await _request('POST', '/api/albums/reorder', body: {'order': orderList});
  }

  Future<void> modifyAlbumLink(
    String albumId,
    String linkId, {
    bool remove = false,
  }) async {
    await _request(
      'POST',
      '/api/albums/${Uri.encodeComponent(albumId)}/links',
      body: {'linkId': linkId, 'action': remove ? 'remove' : 'add'},
    );
  }

  Future<void> propagateAlbumCounts(
    String albumId, {
    int deltaVideos = 0,
    int deltaPhotos = 0,
    int deltaSubAlbums = 0,
    bool includeStartSubAlbumDelta = true,
  }) async {
    await _request(
      'POST',
      '/api/albums/${Uri.encodeComponent(albumId)}/counts',
      body: {
        'deltaVideos': deltaVideos,
        'deltaPhotos': deltaPhotos,
        'deltaSubAlbums': deltaSubAlbums,
        'includeStartSubAlbumDelta': includeStartSubAlbumDelta,
      },
    );
  }

  Future<bool> toggleAlbumBookmark(String albumId) async {
    final data = await _request(
      'POST',
      '/api/albums/${Uri.encodeComponent(albumId)}/bookmark',
    );
    return data['saved'] == true;
  }

  Future<AlbumModel> purchaseAlbum(
    String albumId, {
    required String paymentMethod,
    String? planKey,
    String? couponCode,
    String? orderId,
    String? paymentId,
    String? signature,
  }) async {
    final data = await _request(
      'POST',
      '/api/albums/${Uri.encodeComponent(albumId)}/purchase',
      body: {
        'paymentMethod': paymentMethod,
        if (planKey != null && planKey.isNotEmpty) 'planKey': planKey,
        if (couponCode != null && couponCode.isNotEmpty) 'couponCode': couponCode,
        if (orderId != null) 'orderId': orderId,
        if (paymentId != null) 'paymentId': paymentId,
        if (signature != null) 'signature': signature,
      },
    );
    final m = Map<String, dynamic>.from(data['album'] as Map);
    return AlbumModel.fromMap(m, m['id']?.toString() ?? albumId);
  }

  // ── Watch History ──────────────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchWatchHistory({int limit = 200}) async {
    final data = await _request('GET', '/api/watch-history', query: {
      'limit': limit.toString(),
    });
    final raw = data['history'] as List? ?? const [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> saveWatchHistory({
    required String linkId,
    LinkModel? link,
    int positionMs = 0,
    int totalDurationMs = 0,
  }) async {
    await _request('POST', '/api/watch-history', body: {
      'linkId': linkId,
      if (link != null) ...{
        'title': link.title,
        'thumbnailUrl': link.thumbnailUrl,
        'originalUrl': link.originalUrl,
        'extractedMp4Url': link.extractedMp4Url,
        'category': link.category,
        'isPortrait': link.isPortrait,
      },
      'positionMs': positionMs,
      'totalDurationMs': totalDurationMs,
    });
  }

  Future<void> deleteWatchHistoryItem(String linkId) async {
    await _request(
        'DELETE', '/api/watch-history/${Uri.encodeComponent(linkId)}');
  }

  Future<void> clearWatchHistory() async {
    await _request('DELETE', '/api/watch-history');
  }

  // ── Wallet & Razorpay ──────────────────────────────────────────────────────

  Future<
      ({
        WalletModel wallet,
        List<WalletTransactionModel> transactions,
        List<WithdrawalRequestModel> withdrawals,
      })> fetchWallet() async {
    final data = await _request('GET', '/api/wallet');
    final wMap = Map<String, dynamic>.from(data['wallet'] as Map? ?? {});
    final wallet = WalletModel.fromMap(wMap, wMap['userId']?.toString() ?? '');
    final txs = (data['transactions'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return WalletTransactionModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
    final wds = (data['withdrawals'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return WithdrawalRequestModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
    return (wallet: wallet, transactions: txs, withdrawals: wds);
  }

  Future<({String orderId, String keyId, int amountPaise})> createRazorpayOrder(
      double amountInRupees) async {
    final data = await _request('POST', '/api/razorpay/order', body: {
      'amount': amountInRupees,
    });
    return (
      orderId: data['orderId']?.toString() ?? '',
      keyId: data['keyId']?.toString() ?? '',
      amountPaise: (data['amountPaise'] as num?)?.toInt() ?? 0,
    );
  }

  Future<double> verifyWalletTopup({
    required String orderId,
    required String paymentId,
    required String signature,
    required double amount,
  }) async {
    final data = await _request('POST', '/api/wallet/topup/verify', body: {
      'orderId': orderId,
      'paymentId': paymentId,
      'signature': signature,
      'amount': amount,
    });
    return (data['balance'] as num?)?.toDouble() ?? 0.0;
  }

  Future<void> requestWithdrawal({
    required String userName,
    required String userEmail,
    required double amount,
    required String upiId,
    String bankDetails = '',
    String accountHolderName = '',
    String bankName = '',
    String accountNumber = '',
    String ifscCode = '',
  }) async {
    await _request('POST', '/api/wallet/withdraw', body: {
      'userName': userName,
      'userEmail': userEmail,
      'amount': amount,
      'upiId': upiId,
      'bankDetails': bankDetails,
      'accountHolderName': accountHolderName,
      'bankName': bankName,
      'accountNumber': accountNumber,
      'ifscCode': ifscCode,
    });
  }

  // ── Coupons ────────────────────────────────────────────────────────────────

  Future<List<CouponModel>> fetchMyCoupons() async {
    final data = await _request('GET', '/api/coupons/mine');
    return (data['coupons'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return CouponModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<CouponModel> createCoupon(CouponModel coupon) async {
    final data = await _request('POST', '/api/coupons', body: coupon.toMap());
    final m = Map<String, dynamic>.from(data['coupon'] as Map);
    return CouponModel.fromMap(m, m['id']?.toString() ?? coupon.code);
  }

  Future<CouponModel> validateCoupon({
    required String code,
    required String albumId,
  }) async {
    final data = await _request('POST', '/api/coupons/validate', body: {
      'code': code,
      'albumId': albumId,
    });
    final m = Map<String, dynamic>.from(data['coupon'] as Map);
    return CouponModel.fromMap(m, m['id']?.toString() ?? code);
  }

  // ── Channels, Favourites, Config, Pins, Feedback, Reports ──────────────────

  Future<List<ChannelModel>> fetchChannels() async {
    final data = await _request('GET', '/api/channels');
    return (data['channels'] as List? ?? const []).map((e) {
      return ChannelModel.fromJson(Map<String, dynamic>.from(e as Map));
    }).toList();
  }

  Future<List<ChannelModel>> fetchFavouriteChannels() async {
    final data = await _request('GET', '/api/favourites');
    return (data['channels'] as List? ?? const []).map((e) {
      return ChannelModel.fromJson(Map<String, dynamic>.from(e as Map));
    }).toList();
  }

  Future<void> addFavouriteChannel(ChannelModel channel) async {
    await _request('POST', '/api/favourites', body: channel.toJson());
  }

  Future<void> removeFavouriteChannel(ChannelModel channel) async {
    await _request('DELETE', '/api/favourites', query: {
      'streamUrl': channel.streamUrl,
    });
  }

  Future<Map<String, dynamic>> fetchPublicConfig() async {
    return _request('GET', '/api/config/public');
  }

  Future<List<String>> fetchPinnedIds() async {
    final data = await _request('GET', '/api/pins');
    return (data['pinnedIds'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<void> submitFeedback({
    required String category,
    required String message,
    String? contactEmail,
    String? userId,
    String? userEmail,
    String? userName,
    String? screenshotUrl,
  }) async {
    await _request('POST', '/api/feedbacks', body: {
      'category': category,
      'message': message,
      'contactEmail': contactEmail ?? '',
      'userId': userId ?? '',
      'userEmail': userEmail ?? '',
      'userName': userName ?? '',
      'screenshotUrl': screenshotUrl ?? '',
    });
  }

  Future<void> reportFailedPlayback({
    required String url,
    required String errorMessage,
    String? domain,
    String? linkTitle,
    String? userId,
    String? userName,
    String? userEmail,
  }) async {
    await _request('POST', '/api/playback-reports', body: {
      'url': url,
      'errorMessage': errorMessage,
      'domain': domain ?? '',
      'linkTitle': linkTitle ?? 'Untitled Video',
      'userId': userId ?? '',
      'userName': userName ?? 'Guest / Anonymous',
      'userEmail': userEmail ?? '',
    });
  }

  // ── Authenticated R2 Direct Upload ─────────────────────────────────────────

  Future<String?> uploadToR2({
    required Uint8List bytes,
    required String fileName,
    String folder = 'uploads',
    String contentType = 'image/jpeg',
  }) async {
    final headers = await _headers(jsonBody: false);
    headers['Content-Type'] = contentType;
    final uri = _uri('/api/r2/upload', {
      'folder': folder,
      'fileName': fileName,
    });

    final response = await http
        .post(uri, headers: headers, body: bytes)
        .timeout(const Duration(seconds: 60));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException('R2 upload failed (${response.statusCode})',
          statusCode: response.statusCode);
    }

    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['success'] != true) {
      throw ApiException(decoded['message']?.toString() ?? 'R2 upload failed');
    }
    return decoded['url']?.toString();
  }

  // ── Admin Endpoints ────────────────────────────────────────────────────────

  Future<List<WithdrawalRequestModel>> fetchAdminWithdrawals() async {
    final data = await _request('GET', '/api/admin/withdrawals');
    return (data['withdrawals'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return WithdrawalRequestModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<void> approveWithdrawal(String id) async {
    await _request(
        'POST', '/api/admin/withdrawals/${Uri.encodeComponent(id)}/approve');
  }

  Future<void> rejectWithdrawal(String id, String reason) async {
    await _request(
      'POST',
      '/api/admin/withdrawals/${Uri.encodeComponent(id)}/reject',
      body: {'reason': reason},
    );
  }

  Future<List<WalletTransactionModel>> fetchAdminTransactions() async {
    final data = await _request('GET', '/api/admin/transactions');
    return (data['transactions'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return WalletTransactionModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<List<WalletModel>> fetchAdminWallets() async {
    final data = await _request('GET', '/api/admin/wallets');
    return (data['wallets'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return WalletModel.fromMap(m, m['userId']?.toString() ?? '');
    }).toList();
  }

  Future<Map<String, dynamic>> adminCreditWallet({
    required String target,
    required double amount,
    required String reason,
  }) async {
    return _request('POST', '/api/admin/wallets/credit', body: {
      'target': target,
      'amount': amount,
      'reason': reason,
    });
  }

  Future<List<CouponModel>> fetchAdminCoupons() async {
    final data = await _request('GET', '/api/admin/coupons');
    return (data['coupons'] as List? ?? const []).map((e) {
      final m = Map<String, dynamic>.from(e as Map);
      return CouponModel.fromMap(m, m['id']?.toString() ?? '');
    }).toList();
  }

  Future<void> saveAdminChannel(ChannelModel channel) async {
    await _request('POST', '/api/admin/channels', body: channel.toJson());
  }

  Future<void> deleteAdminChannel(String channelId) async {
    await _request(
        'DELETE', '/api/admin/channels/${Uri.encodeComponent(channelId)}');
  }

  Future<void> saveCustomChannelLogos(Map<String, String> logos) async {
    await _request('POST', '/api/admin/config/custom-logos', body: logos);
  }

  Future<List<String>> togglePinItem(String itemId) async {
    final data = await _request('POST', '/api/admin/pins/toggle', body: {
      'itemId': itemId,
    });
    return (data['pinnedIds'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<List<Map<String, dynamic>>> fetchAdminFeedbacks() async {
    final data = await _request('GET', '/api/admin/feedbacks');
    return (data['feedbacks'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> updateFeedbackStatus(String id, String status) async {
    await _request(
      'PATCH',
      '/api/admin/feedbacks/${Uri.encodeComponent(id)}',
      body: {'status': status},
    );
  }

  Future<void> deleteFeedback(String id) async {
    await _request(
        'DELETE', '/api/admin/feedbacks/${Uri.encodeComponent(id)}');
  }

  Future<List<Map<String, dynamic>>> fetchAdminPlaybackReports() async {
    final data = await _request('GET', '/api/admin/playback-reports');
    return (data['reports'] as List? ?? const [])
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> updatePlaybackReportStatus(String id, String status) async {
    await _request(
      'PATCH',
      '/api/admin/playback-reports/${Uri.encodeComponent(id)}',
      body: {'status': status},
    );
  }

  Future<void> deletePlaybackReport(String id) async {
    await _request(
        'DELETE', '/api/admin/playback-reports/${Uri.encodeComponent(id)}');
  }

  Future<Map<String, dynamic>> fetchAdminConfig() async {
    return _request('GET', '/api/admin/config');
  }

  Future<void> saveAdminConfig({
    Map<String, dynamic>? razorpay,
    Map<String, dynamic>? r2,
  }) async {
    await _request('PUT', '/api/admin/config', body: {
      'razorpay': ?razorpay,
      'r2': ?r2,
    });
  }
}
