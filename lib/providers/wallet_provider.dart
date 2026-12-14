import 'package:flutter/material.dart';
import '../models/album_model.dart';
import '../models/wallet_model.dart';
import '../services/cloudflare_api_service.dart';

class WalletProvider extends ChangeNotifier {
  final CloudflareApiService _api = CloudflareApiService.instance;

  WalletModel? _wallet;
  List<WalletTransactionModel> _transactions = [];
  List<WithdrawalRequestModel> _userWithdrawals = [];
  List<WithdrawalRequestModel> _allAdminWithdrawals = [];
  bool _isLoading = false;
  String _currentUserId = '';

  List<WalletTransactionModel> _allAdminTransactions = [];
  List<WalletModel> _allUserWallets = [];

  WalletModel? get wallet => _wallet;
  double get balance => _wallet?.balance ?? 0.0;
  double get totalEarnings => _wallet?.totalEarnings ?? 0.0;
  double get totalWithdrawn => _wallet?.totalWithdrawn ?? 0.0;
  List<WalletTransactionModel> get transactions => _transactions;
  List<WithdrawalRequestModel> get userWithdrawals => _userWithdrawals;
  List<WithdrawalRequestModel> get allAdminWithdrawals => _allAdminWithdrawals;
  List<WalletTransactionModel> get allAdminTransactions =>
      _allAdminTransactions;
  List<WalletModel> get allUserWallets => _allUserWallets;
  bool get isLoading => _isLoading;

  /// Fetch current user's wallet, transactions, and withdrawals from Cloudflare D1
  Future<void> loadWallet(String userId) async {
    _currentUserId = userId;
    if (userId.isEmpty) return;

    try {
      final res = await _api.fetchWallet();
      _wallet = res.wallet;
      _transactions = res.transactions;
      _userWithdrawals = res.withdrawals;
      notifyListeners();
    } catch (e) {
      debugPrint('WalletProvider.loadWallet error: $e');
    }
  }

  /// Admin: Fetch all withdrawal requests
  Future<void> loadAdminWithdrawals() async {
    try {
      _allAdminWithdrawals = await _api.fetchAdminWithdrawals();
      notifyListeners();
    } catch (e) {
      debugPrint('WalletProvider.loadAdminWithdrawals error: $e');
    }
  }

  /// Admin: Fetch all wallet transactions across all users
  Future<void> loadAllAdminTransactions() async {
    try {
      _allAdminTransactions = await _api.fetchAdminTransactions();
      notifyListeners();
    } catch (e) {
      debugPrint('WalletProvider.loadAllAdminTransactions error: $e');
    }
  }

  /// Admin: Fetch all user wallets
  Future<void> loadAllUserWallets() async {
    try {
      _allUserWallets = await _api.fetchAdminWallets();
      notifyListeners();
    } catch (e) {
      debugPrint('WalletProvider.loadAllUserWallets error: $e');
    }
  }

  /// Verify Razorpay HMAC-SHA256 payment server-side and credit wallet atomically
  Future<bool> verifyAndTopUpWallet({
    required String orderId,
    required String paymentId,
    required String signature,
    required double amount,
  }) async {
    if (_currentUserId.isEmpty || amount <= 0) return false;

    _isLoading = true;
    notifyListeners();

    try {
      await _api.verifyWalletTopup(
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
        amount: amount,
      );
      await loadWallet(_currentUserId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("verifyAndTopUpWallet Error: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Purchase Paid Album atomically using Wallet Balance
  Future<AlbumModel?> purchaseAlbumWithWallet(
    AlbumModel album,
    String currentUserId,
    String currentUserName, {
    double? selectedPrice,
    String? selectedPlanKey,
    String? couponCode,
  }) async {
    final effectivePrice = selectedPrice ?? album.price;
    if (balance < effectivePrice) return null;

    _isLoading = true;
    notifyListeners();

    try {
      final updatedAlbum = await _api.purchaseAlbum(
        album.id,
        paymentMethod: 'wallet',
        planKey: selectedPlanKey ?? album.subscriptionDuration,
        couponCode: couponCode,
      );
      await loadWallet(currentUserId);
      _isLoading = false;
      notifyListeners();
      return updatedAlbum;
    } catch (e) {
      debugPrint("purchaseAlbumWithWallet Error: $e");
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Purchase Paid Album via Razorpay with server-side signature verification
  Future<AlbumModel?> purchaseAlbumWithRazorpay(
    AlbumModel album,
    String currentUserId,
    String currentUserName, {
    required String orderId,
    required String paymentId,
    required String signature,
    double? selectedPrice,
    String? selectedPlanKey,
    String? couponCode,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      final updatedAlbum = await _api.purchaseAlbum(
        album.id,
        paymentMethod: 'razorpay',
        planKey: selectedPlanKey ?? album.subscriptionDuration,
        couponCode: couponCode,
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
      );
      await loadWallet(currentUserId);
      _isLoading = false;
      notifyListeners();
      return updatedAlbum;
    } catch (e) {
      debugPrint("purchaseAlbumWithRazorpay Error: $e");
      _isLoading = false;
      notifyListeners();
      return null;
    }
  }

  /// Submit Withdrawal Request (atomically deducts balance on server)
  Future<bool> requestWithdrawal({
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
    if (_currentUserId.isEmpty || amount <= 0 || amount > balance) return false;

    _isLoading = true;
    notifyListeners();

    try {
      await _api.requestWithdrawal(
        userName: userName,
        userEmail: userEmail,
        amount: amount,
        upiId: upiId,
        bankDetails: bankDetails,
        accountHolderName: accountHolderName,
        bankName: bankName,
        accountNumber: accountNumber,
        ifscCode: ifscCode,
      );
      await loadWallet(_currentUserId);
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("requestWithdrawal Error: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Admin Approve Withdrawal Request
  Future<bool> approveWithdrawal(WithdrawalRequestModel req) async {
    try {
      await _api.approveWithdrawal(req.id);
      await loadAdminWithdrawals();
      return true;
    } catch (e) {
      debugPrint("approveWithdrawal Error: $e");
      return false;
    }
  }

  /// Admin Reject Withdrawal Request (Atomically refunds balance on server)
  Future<bool> rejectWithdrawal(
      WithdrawalRequestModel req, String reason) async {
    try {
      await _api.rejectWithdrawal(req.id, reason);
      await loadAdminWithdrawals();
      return true;
    } catch (e) {
      debugPrint("rejectWithdrawal Error: $e");
      return false;
    }
  }

  Future<void> updateWithdrawalStatus(
      WithdrawalRequestModel req, String newStatus,
      {String reason = ''}) async {
    if (newStatus == 'approved') {
      await approveWithdrawal(req);
    } else if (newStatus == 'rejected') {
      await rejectWithdrawal(req, reason);
    }
  }

  Future<bool> adminCreditUserWallet(
      String targetUserId, double amount, String reason) async {
    final res =
        await adminCreditUserWalletOrEmail(targetUserId, amount, reason);
    return (res['success'] as bool?) ?? false;
  }

  Future<Map<String, dynamic>> adminCreditUserWalletOrEmail(
      String targetInput, double amount, String reason) async {
    final cleanInput = targetInput.trim();
    if (cleanInput.isEmpty || amount <= 0) {
      return {
        'success': false,
        'message': 'Please enter a valid User ID or Email and Amount.'
      };
    }

    try {
      final res = await _api.adminCreditWallet(
        target: cleanInput,
        amount: amount,
        reason: reason,
      );
      await loadAllUserWallets();
      await loadAllAdminTransactions();
      return res;
    } catch (e) {
      debugPrint("adminCreditUserWallet Error: $e");
      return {'success': false, 'message': 'Failed to credit wallet: $e'};
    }
  }
}
