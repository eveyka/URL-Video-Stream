import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'cloudflare_api_service.dart';

class RazorpayConfigModel {
  final String keyId;
  final bool isEnabled;
  final bool hasSecretConfigured;

  RazorpayConfigModel({
    this.keyId = '',
    this.isEnabled = false,
    this.hasSecretConfigured = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'keyId': keyId,
      'isEnabled': isEnabled,
    };
  }

  factory RazorpayConfigModel.fromMap(Map<String, dynamic>? map) {
    if (map == null) return RazorpayConfigModel();
    return RazorpayConfigModel(
      keyId: map['keyId']?.toString() ?? '',
      isEnabled: map['isEnabled'] == true,
      hasSecretConfigured: map['hasSecretConfigured'] == true,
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
  static final CloudflareApiService _api = CloudflareApiService.instance;

  /// Get public Razorpay configuration (never exposes keySecret to client)
  static Future<RazorpayConfigModel> getConfig() async {
    try {
      final data = await _api.fetchPublicConfig();
      final rz = data['razorpay'] as Map?;
      if (rz != null) {
        return RazorpayConfigModel.fromMap(Map<String, dynamic>.from(rz));
      }
    } catch (e) {
      debugPrint('RazorpayService.getConfig error: $e');
    }
    return RazorpayConfigModel();
  }

  /// Get admin Razorpay configuration status
  static Future<RazorpayConfigModel> getAdminConfig() async {
    try {
      final data = await _api.fetchAdminConfig();
      final rz = data['razorpay'] as Map?;
      if (rz != null) {
        return RazorpayConfigModel.fromMap(Map<String, dynamic>.from(rz));
      }
    } catch (e) {
      debugPrint('RazorpayService.getAdminConfig error: $e');
    }
    return RazorpayConfigModel();
  }

  /// Save / Update non-secret Razorpay configuration via Admin API
  static Future<void> saveConfig(RazorpayConfigModel config) async {
    await _api.saveAdminConfig(razorpay: config.toMap());
  }

  /// Creates an authoritative server-side Razorpay order, then launches Razorpay Checkout SDK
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

    late ({String orderId, String keyId, int amountPaise}) order;
    try {
      order = await _api.createRazorpayOrder(amount);
    } catch (e) {
      return RazorpayCheckoutResult(
        success: false,
        message: "Failed to initialize payment order: $e",
      );
    }

    final Completer<RazorpayCheckoutResult> completer =
        Completer<RazorpayCheckoutResult>();
    late Razorpay razorpay;

    try {
      razorpay = Razorpay();

      razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS,
          (PaymentSuccessResponse response) {
        debugPrint("Razorpay Payment SUCCESS: ${response.paymentId}");
        if (!completer.isCompleted) {
          completer.complete(
            RazorpayCheckoutResult(
              success: true,
              message: "Payment authorized — verifying with server...",
              paymentId: response.paymentId,
              orderId: response.orderId ?? order.orderId,
              signature: response.signature,
            ),
          );
        }
        try {
          razorpay.clear();
        } catch (_) {}
      });

      razorpay.on(Razorpay.EVENT_PAYMENT_ERROR,
          (PaymentFailureResponse response) {
        debugPrint(
            "Razorpay Payment ERROR: ${response.code} - ${response.message}");
        if (!completer.isCompleted) {
          final errorMsg =
              response.message != null && response.message!.isNotEmpty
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

      razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET,
          (ExternalWalletResponse response) {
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

      final options = {
        'key': order.keyId.isNotEmpty ? order.keyId : config.keyId.trim(),
        'amount': order.amountPaise,
        'order_id': order.orderId,
        'name': 'LinkStream Play',
        'description': description,
        'prefill': {
          'contact': '',
          'email':
              userEmail.isNotEmpty ? userEmail : 'customer@linkstream.app',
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
