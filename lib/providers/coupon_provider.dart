import 'package:flutter/material.dart';
import '../models/album_model.dart';
import '../models/coupon_model.dart';
import '../services/cloudflare_api_service.dart';

class CouponProvider extends ChangeNotifier {
  final CloudflareApiService _api = CloudflareApiService.instance;

  List<CouponModel> _userCoupons = [];
  List<CouponModel> _adminCoupons = [];
  bool _isLoading = false;

  List<CouponModel> get userCoupons => _userCoupons;
  List<CouponModel> get adminCoupons => _adminCoupons;
  bool get isLoading => _isLoading;

  /// Load current user's generated coupons from Cloudflare D1
  Future<void> loadUserCoupons(String userId) async {
    if (userId.isEmpty) return;
    try {
      _userCoupons = await _api.fetchMyCoupons();
      notifyListeners();
    } catch (e) {
      debugPrint('CouponProvider.loadUserCoupons error: $e');
    }
  }

  /// Load Admin Global Coupons (Admin-only endpoint)
  Future<void> loadAdminCoupons() async {
    try {
      _adminCoupons = await _api.fetchAdminCoupons();
      notifyListeners();
    } catch (e) {
      debugPrint('CouponProvider.loadAdminCoupons error: $e');
    }
  }

  /// Create a new Coupon (Validates code format: US... for User, AM... for Admin)
  Future<String?> createCoupon(CouponModel coupon, bool isAdmin) async {
    final codeUpper = coupon.code.trim().toUpperCase();

    if (isAdmin) {
      if (!codeUpper.startsWith('AM')) {
        return "Admin coupon code MUST start with 'AM' (e.g. AMVIP50)";
      }
    } else {
      if (!codeUpper.startsWith('US')) {
        return "User coupon code MUST start with 'US' (e.g. US50OFF)";
      }
    }

    _isLoading = true;
    notifyListeners();

    try {
      final finalCoupon = CouponModel(
        id: codeUpper,
        code: codeUpper,
        createdByUserId: coupon.createdByUserId,
        createdByUserName: coupon.createdByUserName,
        isAdminGlobal: isAdmin,
        discountType: coupon.discountType,
        discountValue: coupon.discountValue,
        expiryDate: coupon.expiryDate,
        maxUses: coupon.maxUses,
        usedCount: 0,
        isActive: true,
      );

      final created = await _api.createCoupon(finalCoupon);
      if (isAdmin) {
        _adminCoupons.insert(0, created);
      } else {
        _userCoupons.insert(0, created);
      }

      _isLoading = false;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint("createCoupon Error: $e");
      _isLoading = false;
      notifyListeners();
      return e.toString();
    }
  }

  /// Validate Coupon code for an Album Purchase via server
  Future<({CouponModel? coupon, String? error})> validateCoupon({
    required String code,
    required AlbumModel album,
  }) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      return (coupon: null, error: "Please enter a coupon code");
    }

    try {
      final coupon = await _api.validateCoupon(
        code: cleanCode,
        albumId: album.id,
      );
      return (coupon: coupon, error: null);
    } catch (e) {
      return (coupon: null, error: e.toString());
    }
  }
}
