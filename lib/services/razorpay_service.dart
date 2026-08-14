import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

class RazorpayConfigModel {
  final String keyId;
  final String keySecret;
  final bool isEnabled;

  RazorpayConfigModel({
    this.keyId = '',
    this.keySecret = '',
    this.isEnabled = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'keyId': keyId,
      'keySecret': keySecret,
      'isEnabled': isEnabled,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  factory RazorpayConfigModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return RazorpayConfigModel();
    return RazorpayConfigModel(
      keyId: map['keyId'] ?? '',
      keySecret: map['keySecret'] ?? '',
      isEnabled: map['isEnabled'] ?? false,
    );
  }

  bool get isValid => keyId.trim().isNotEmpty;
}

class RazorpayCheckoutResult {
  final bool success;
  final String message;
  final String? paymentId;
  final String? orderId;
  final String? signature;

  RazorpayCheckoutResult({
    required this.success,
    required this.message,
    this.paymentId,
    this.orderId,
    this.signature,
  });
}

class RazorpayService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const String _configDocPath = 'admin_settings/razorpay_config';

  /// Get current Razorpay configuration from Firestore
  static Future<RazorpayConfigModel> getConfig() async {
    try {
      final doc = await _db.doc(_configDocPath).get();
      if (doc.exists && doc.data() != null) {
        return RazorpayConfigModel.fromMap(doc.data()!);
      }
    } catch (e) {
      debugPrint('RazorpayService.getConfig error: $e');
    }
    return RazorpayConfigModel();
  }

  /// Save / Update Razorpay configuration in Firestore
  static Future<void> saveConfig(RazorpayConfigModel config) async {
    await _db.doc(_configDocPath).set(config.toMap(), SetOptions(merge: true));
  }

  /// Launches Official Razorpay Payment SDK Gateway
  static Future<RazorpayCheckoutResult> processPayment({
    required double amount,
    required String userEmail,
    required String userName,
    required String description,
  }) async {
    final config = await getConfig();

    if (!config.isEnabled) {
      return RazorpayCheckoutResult(
        success: false,
        message: "Razorpay Gateway is turned OFF by Admin.",
      );
    }

    if (!config.isValid) {
      return RazorpayCheckoutResult(
        success: false,
        message: "Razorpay Key ID is not configured in Admin Panel.",
      );
    }

    final Completer<RazorpayCheckoutResult> completer = Completer<RazorpayCheckoutResult>();
    late Razorpay razorpay;

    try {
      razorpay = Razorpay();

      razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse response) {
        debugPrint("Razorpay Payment SUCCESS: ${response.paymentId}");
        if (!completer.isCompleted) {
          completer.complete(
            RazorpayCheckoutResult(
              success: true,
              message: "Payment verified successfully by Razorpay!",
              paymentId: response.paymentId,
              orderId: response.orderId,
              signature: response.signature,
            ),
          );
        }
        try {
          razorpay.clear();
        } catch (_) {}
      });

      razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse response) {
        debugPrint("Razorpay Payment ERROR: ${response.code} - ${response.message}");
        if (!completer.isCompleted) {
          final errorMsg = response.message != null && response.message!.isNotEmpty
              ? response.message!
              : "Payment cancelled or failed (Code: ${response.code})";
          completer.complete(
            RazorpayCheckoutResult(
              success: false,
              message: errorMsg,
            ),
          );
        }
        try {
          razorpay.clear();
        } catch (_) {}
      });

      razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, (ExternalWalletResponse response) {
        debugPrint("Razorpay External Wallet: ${response.walletName}");
        if (!completer.isCompleted) {
          completer.complete(
            RazorpayCheckoutResult(
              success: false,
              message: "External Wallet selected: ${response.walletName}",
            ),
          );
        }
        try {
          razorpay.clear();
        } catch (_) {}
      });

      final amountInPaise = (amount * 100).toInt();

      final options = {
        'key': config.keyId.trim(),
        'amount': amountInPaise,
        'name': 'LinkStream Play',
        'description': description,
        'prefill': {
          'contact': '',
          'email': userEmail.isNotEmpty ? userEmail : 'customer@linkstream.app',
        },
        'external': {
          'wallets': ['paytm']
        }
      };

      razorpay.open(options);
    } catch (e) {
      debugPrint("Razorpay open error: $e");
      if (!completer.isCompleted) {
        completer.complete(
          RazorpayCheckoutResult(
            success: false,
            message: "Failed to launch Razorpay gateway: ${e.toString()}",
          ),
        );
      }
    }

    return completer.future;
  }
}
