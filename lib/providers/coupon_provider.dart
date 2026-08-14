import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/album_model.dart';
import '../models/coupon_model.dart';

class CouponProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  List<CouponModel> _userCoupons = [];
  List<CouponModel> _adminCoupons = [];
  bool _isLoading = false;

  List<CouponModel> get userCoupons => _userCoupons;
  List<CouponModel> get adminCoupons => _adminCoupons;
  bool get isLoading => _isLoading;

  /// Listen to current user's generated coupons
  void listenToUserCoupons(String userId) {
    if (userId.isEmpty) return;
    _db
        .collection('coupons')
        .where('createdByUserId', isEqualTo: userId)
        .snapshots()
        .listen((query) {
      _userCoupons = query.docs
          .map((doc) => CouponModel.fromMap(doc.data(), doc.id))
          .toList();
      notifyListeners();
    });
  }

  /// Listen to Admin Global Coupons
  void listenToAdminCoupons() {
    _db
        .collection('coupons')
        .where('isAdminGlobal', isEqualTo: true)
        .snapshots()
        .listen((query) {
      _adminCoupons = query.docs
          .map((doc) => CouponModel.fromMap(doc.data(), doc.id))
          .toList();
      notifyListeners();
    });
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
      // Check if code already exists
      final existing = await _db
          .collection('coupons')
          .where('code', isEqualTo: codeUpper)
          .get();

      if (existing.docs.isNotEmpty) {
        _isLoading = false;
        notifyListeners();
        return "Coupon code '$codeUpper' already exists!";
      }

      final docRef = _db.collection('coupons').doc(codeUpper);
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

      await docRef.set(finalCoupon.toMap());

      _isLoading = false;
      notifyListeners();
      return null; // Success!
    } catch (e) {
      debugPrint("createCoupon Error: $e");
      _isLoading = false;
      notifyListeners();
      return "Failed to create coupon: $e";
    }
  }

  /// Validate & Apply Coupon code for an Album Purchase
  Future<({CouponModel? coupon, String? error})> validateCoupon({
    required String code,
    required AlbumModel album,
  }) async {
    final cleanCode = code.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      return (coupon: null, error: "Please enter a coupon code");
    }

    try {
      final doc = await _db.collection('coupons').doc(cleanCode).get();
      if (!doc.exists || doc.data() == null) {
        return (coupon: null, error: "Invalid coupon code '$cleanCode'");
      }

      final coupon = CouponModel.fromMap(doc.data()!, doc.id);

      if (!coupon.isActive) {
        return (coupon: null, error: "This coupon is currently inactive.");
      }

      if (coupon.usedCount >= coupon.maxUses) {
        return (coupon: null, error: "Coupon usage limit reached.");
      }

      if (coupon.expiryDate != null &&
          DateTime.now().isAfter(coupon.expiryDate!)) {
        return (coupon: null, error: "This coupon has expired.");
      }

      // Check User coupon (US...) vs Admin coupon (AM...) rule
      if (cleanCode.startsWith('US')) {
        if (coupon.createdByUserId != album.userId) {
          return (
            coupon: null,
            error:
                "User coupon '$cleanCode' is only valid for albums created by ${coupon.createdByUserName}."
          );
        }
      }

      if (!coupon.isValidForAlbum(album)) {
        return (
          coupon: null,
          error: "Coupon is not applicable to this album."
        );
      }

      return (coupon: coupon, error: null);
    } catch (e) {
      debugPrint("validateCoupon Error: $e");
      return (coupon: null, error: "Error checking coupon code.");
    }
  }

  /// Increment coupon usage count after successful purchase
  Future<void> incrementCouponUses(String couponCode) async {
    try {
      final docRef = _db.collection('coupons').doc(couponCode.toUpperCase());
      await docRef.update({
        'usedCount': FieldValue.increment(1),
      });
    } catch (e) {
      debugPrint("incrementCouponUses Error: $e");
    }
  }
}
