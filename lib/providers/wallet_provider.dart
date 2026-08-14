import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../models/album_model.dart';
import '../models/wallet_model.dart';

class WalletProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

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
  List<WalletTransactionModel> get allAdminTransactions => _allAdminTransactions;
  List<WalletModel> get allUserWallets => _allUserWallets;
  bool get isLoading => _isLoading;

  /// Start listening to live Firestore streams for current user's wallet
  void listenToWallet(String userId) {
    _currentUserId = userId;
    if (userId.isEmpty) return;

    // Listen to Wallet Doc
    _db.collection('wallets').doc(userId).snapshots().listen((snapshot) {
      if (snapshot.exists) {
        _wallet = WalletModel.fromMap(snapshot.data(), userId);
      } else {
        _wallet = WalletModel(userId: userId, updatedAt: DateTime.now());
      }
      notifyListeners();
    });

    // Listen to Transactions
    _db
        .collection('wallets')
        .doc(userId)
        .collection('transactions')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .listen((query) {
      _transactions = query.docs
          .map((doc) => WalletTransactionModel.fromMap(doc.data(), doc.id))
          .toList();
      notifyListeners();
    });

    // Listen to User Withdrawals
    _db
        .collection('withdrawals')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .listen((query) {
      _userWithdrawals = query.docs
          .map((doc) => WithdrawalRequestModel.fromMap(doc.data(), doc.id))
          .toList();
      notifyListeners();
    });
  }

  /// Listen to all withdrawal requests for Admin Panel (sorted recent 1st at top)
  void listenToAdminWithdrawals() {
    _db.collection('withdrawals').snapshots().listen((query) {
      _allAdminWithdrawals = query.docs
          .map((doc) => WithdrawalRequestModel.fromMap(doc.data(), doc.id))
          .toList();
      _allAdminWithdrawals.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      notifyListeners();
    });
  }

  /// Listen to all transactions across all users for Admin Panel (sorted recent 1st at top)
  void listenToAllAdminTransactions() {
    _db.collectionGroup('transactions').snapshots().listen((query) {
      _allAdminTransactions = query.docs
          .map((doc) => WalletTransactionModel.fromMap(doc.data(), doc.id))
          .toList();
      _allAdminTransactions.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      notifyListeners();
    });
  }

  /// Listen to all user wallets for Admin Panel
  void listenToAllUserWallets() {
    _db.collection('wallets').snapshots().listen((query) {
      _allUserWallets = query.docs
          .map((doc) => WalletModel.fromMap(doc.data(), doc.id))
          .toList();
      _allUserWallets.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      notifyListeners();
    });
  }

  /// Add Money / Top-up Wallet Balance
  Future<bool> topUpWallet(double amount, String paymentMethod) async {
    if (_currentUserId.isEmpty || amount <= 0) return false;

    _isLoading = true;
    notifyListeners();

    try {
      final walletRef = _db.collection('wallets').doc(_currentUserId);
      final newBalance = balance + amount;

      await walletRef.set({
        'userId': _currentUserId,
        'balance': newBalance,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Record Transaction
      final txId = DateTime.now().millisecondsSinceEpoch.toString();
      await walletRef.collection('transactions').doc(txId).set({
        'id': txId,
        'userId': _currentUserId,
        'amount': amount,
        'type': 'topup',
        'title': 'Wallet Top Up ($paymentMethod)',
        'description': 'Added ₹$amount to wallet via $paymentMethod',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("topUpWallet Error: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Purchase Paid Album using Wallet Balance
  Future<bool> purchaseAlbumWithWallet(
      AlbumModel album,
      String currentUserId,
      String currentUserName, {
      double? selectedPrice,
      String? selectedPlanKey,
  }) async {
    final effectivePrice = selectedPrice ?? album.price;
    final effectivePlanKey = selectedPlanKey ?? album.subscriptionDuration;

    if (balance < effectivePrice) {
      return false;
    }

    _isLoading = true;
    notifyListeners();

    try {
      final newBuyerBalance = balance - effectivePrice;

      // 1. Deduct from Buyer's Wallet
      final buyerWalletRef = _db.collection('wallets').doc(currentUserId);
      await buyerWalletRef.set({
        'balance': newBuyerBalance,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      final txId1 = DateTime.now().millisecondsSinceEpoch.toString();
      await buyerWalletRef.collection('transactions').doc(txId1).set({
        'id': txId1,
        'userId': currentUserId,
        'amount': -effectivePrice,
        'type': 'purchase',
        'title': "Purchased Album '${album.title}'",
        'description': 'Paid ₹${effectivePrice.toStringAsFixed(2)} using wallet balance',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 2. Add Earning to Creator / Owner's Wallet (85% to creator, 15% platform fee)
      if (album.userId.isNotEmpty && album.userId != currentUserId) {
        final ownerWalletRef = _db.collection('wallets').doc(album.userId);
        final ownerDoc = await ownerWalletRef.get();
        final ownerCurrentBal = (ownerDoc.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        final ownerCurrentEarnings = (ownerDoc.data()?['totalEarnings'] as num?)?.toDouble() ?? 0.0;

        final creatorEarnings = effectivePrice * 0.85; // 85% to creator
        final platformFee = effectivePrice * 0.15; // 15% platform fee

        await ownerWalletRef.set({
          'userId': album.userId,
          'balance': ownerCurrentBal + creatorEarnings,
          'totalEarnings': ownerCurrentEarnings + creatorEarnings,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        final txId2 = "${DateTime.now().millisecondsSinceEpoch}_sale";
        await ownerWalletRef.collection('transactions').doc(txId2).set({
          'id': txId2,
          'userId': album.userId,
          'amount': creatorEarnings,
          'type': 'sale_earning',
          'title': "Album Sale Earning: '${album.title}'",
          'description': "$currentUserName purchased your album for ₹${effectivePrice.toStringAsFixed(2)}. (85% Credited: ₹${creatorEarnings.toStringAsFixed(2)}, 15% Platform Fee: ₹${platformFee.toStringAsFixed(2)})",
          'status': 'success',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // 3. Update Album document to add currentUserId to purchasedUserIds, purchaseTypes & purchaseExpiries
      final updatedPurchased = [...album.purchasedUserIds, currentUserId];
      final updatedExpiries = Map<String, String>.from(album.purchaseExpiries);
      final updatedTypes = Map<String, String>.from(album.purchaseTypes);

      updatedTypes[currentUserId] = effectivePlanKey;

      if (effectivePlanKey != 'lifetime') {
        final duration = AlbumModel.getDurationForPlan(effectivePlanKey);
        final expiryDate = DateTime.now().add(duration);
        updatedExpiries[currentUserId] = expiryDate.toIso8601String();
      }

      await _db.collection('albums').doc(album.id).update({
        'purchasedUserIds': updatedPurchased,
        'purchaseTypes': updatedTypes,
        'purchaseExpiries': updatedExpiries,
      });

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("purchaseAlbumWithWallet Error: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Purchase Paid Album via Direct Razorpay Payment Gateway
  Future<bool> purchaseAlbumWithRazorpay(
      AlbumModel album,
      String currentUserId,
      String currentUserName, {
      double? selectedPrice,
      String? selectedPlanKey,
  }) async {
    final effectivePrice = selectedPrice ?? album.price;
    final effectivePlanKey = selectedPlanKey ?? album.subscriptionDuration;

    _isLoading = true;
    notifyListeners();

    try {
      // Record purchase transaction for buyer
      final buyerWalletRef = _db.collection('wallets').doc(currentUserId);
      final txId1 = DateTime.now().millisecondsSinceEpoch.toString();
      await buyerWalletRef.collection('transactions').doc(txId1).set({
        'id': txId1,
        'userId': currentUserId,
        'amount': -effectivePrice,
        'type': 'purchase',
        'title': "Purchased Album '${album.title}' (Razorpay)",
        'description': 'Paid ₹${effectivePrice.toStringAsFixed(2)} via Razorpay Gateway',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Credit Creator / Owner Wallet (85% to creator, 15% platform fee)
      if (album.userId.isNotEmpty && album.userId != currentUserId) {
        final ownerWalletRef = _db.collection('wallets').doc(album.userId);
        final ownerDoc = await ownerWalletRef.get();
        final ownerCurrentBal = (ownerDoc.data()?['balance'] as num?)?.toDouble() ?? 0.0;
        final ownerCurrentEarnings = (ownerDoc.data()?['totalEarnings'] as num?)?.toDouble() ?? 0.0;

        final creatorEarnings = effectivePrice * 0.85; // 85% to creator
        final platformFee = effectivePrice * 0.15; // 15% platform fee

        await ownerWalletRef.set({
          'userId': album.userId,
          'balance': ownerCurrentBal + creatorEarnings,
          'totalEarnings': ownerCurrentEarnings + creatorEarnings,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        final txId2 = "${DateTime.now().millisecondsSinceEpoch}_sale";
        await ownerWalletRef.collection('transactions').doc(txId2).set({
          'id': txId2,
          'userId': album.userId,
          'amount': creatorEarnings,
          'type': 'sale_earning',
          'title': "Album Sale Earning: '${album.title}'",
          'description': "$currentUserName purchased your album via Razorpay. (85% Credited: ₹${creatorEarnings.toStringAsFixed(2)}, 15% Platform Fee: ₹${platformFee.toStringAsFixed(2)})",
          'status': 'success',
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Update Album purchasedUserIds, purchaseTypes & purchaseExpiries
      final updatedPurchased = [...album.purchasedUserIds, currentUserId];
      final updatedExpiries = Map<String, String>.from(album.purchaseExpiries);
      final updatedTypes = Map<String, String>.from(album.purchaseTypes);

      updatedTypes[currentUserId] = effectivePlanKey;

      if (effectivePlanKey != 'lifetime') {
        final duration = AlbumModel.getDurationForPlan(effectivePlanKey);
        final expiryDate = DateTime.now().add(duration);
        updatedExpiries[currentUserId] = expiryDate.toIso8601String();
      }

      await _db.collection('albums').doc(album.id).update({
        'purchasedUserIds': updatedPurchased,
        'purchaseTypes': updatedTypes,
        'purchaseExpiries': updatedExpiries,
      });

      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint("purchaseAlbumWithRazorpay Error: $e");
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Submit Withdrawal Request (Deducts balance immediately!)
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
      final reqId = DateTime.now().millisecondsSinceEpoch.toString();

      // 1. Create withdrawal request document
      await _db.collection('withdrawals').doc(reqId).set({
        'id': reqId,
        'userId': _currentUserId,
        'userName': userName,
        'userEmail': userEmail,
        'amount': amount,
        'upiId': upiId,
        'bankDetails': bankDetails,
        'accountHolderName': accountHolderName,
        'bankName': bankName,
        'accountNumber': accountNumber,
        'ifscCode': ifscCode,
        'status': 'pending',
        'rejectionReason': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // 2. Deduct requested amount from user's wallet immediately!
      final userWalletRef = _db.collection('wallets').doc(_currentUserId);
      final currentDoc = await userWalletRef.get();
      final currentBal = (currentDoc.data()?['balance'] as num?)?.toDouble() ?? 0.0;
      final newBal = (currentBal - amount).clamp(0.0, double.infinity);

      await userWalletRef.set({
        'balance': newBal,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 3. Record transaction log
      final txId = DateTime.now().millisecondsSinceEpoch.toString();
      final payoutTargetStr = upiId.isNotEmpty
          ? 'UPI ($upiId)'
          : (accountNumber.isNotEmpty ? 'Bank ($accountNumber)' : 'Bank');

      await userWalletRef.collection('transactions').doc(txId).set({
        'id': txId,
        'userId': _currentUserId,
        'amount': -amount,
        'type': 'withdrawal',
        'title': 'Withdrawal Requested',
        'description': 'Requested ₹${amount.toStringAsFixed(2)} via $payoutTargetStr. Pending admin review.',
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });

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
      // 1. Update withdrawal status
      await _db.collection('withdrawals').doc(req.id).update({
        'status': 'approved',
        'processedAt': FieldValue.serverTimestamp(),
      });

      // 2. Increment user's totalWithdrawn metric
      final userWalletRef = _db.collection('wallets').doc(req.userId);
      final doc = await userWalletRef.get();
      final currentWithdrawn = (doc.data()?['totalWithdrawn'] as num?)?.toDouble() ?? 0.0;

      await userWalletRef.set({
        'totalWithdrawn': currentWithdrawn + req.amount,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 3. Update or log success transaction
      final txId = DateTime.now().millisecondsSinceEpoch.toString();
      await userWalletRef.collection('transactions').doc(txId).set({
        'id': txId,
        'userId': req.userId,
        'amount': 0.0,
        'type': 'withdrawal',
        'title': 'Withdrawal Approved & Sent',
        'description': 'Payout of ₹${req.netReceived.toStringAsFixed(2)} approved & transferred (15% Fee: ₹${req.platformFee.toStringAsFixed(2)}). Target: ${req.formattedPayoutTarget}',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      debugPrint("approveWithdrawal Error: $e");
      return false;
    }
  }

  /// Admin Reject Withdrawal Request (Auto Refunds money back to User Wallet!)
  Future<bool> rejectWithdrawal(WithdrawalRequestModel req, String reason) async {
    try {
      final cleanReason = reason.trim().isNotEmpty ? reason.trim() : 'Rejected by Admin';

      // 1. Update withdrawal status & rejection reason
      await _db.collection('withdrawals').doc(req.id).update({
        'status': 'rejected',
        'rejectionReason': cleanReason,
        'processedAt': FieldValue.serverTimestamp(),
      });

      // 2. Refund requested amount back to User's wallet balance!
      final userWalletRef = _db.collection('wallets').doc(req.userId);
      final doc = await userWalletRef.get();
      final currentBal = (doc.data()?['balance'] as num?)?.toDouble() ?? 0.0;
      final refundedBal = currentBal + req.amount;

      await userWalletRef.set({
        'balance': refundedBal,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 3. Log refund transaction
      final txId = DateTime.now().millisecondsSinceEpoch.toString();
      await userWalletRef.collection('transactions').doc(txId).set({
        'id': txId,
        'userId': req.userId,
        'amount': req.amount,
        'type': 'admin_credit',
        'title': 'Withdrawal Request Refunded',
        'description': '₹${req.amount.toStringAsFixed(2)} refunded to wallet. Reason: $cleanReason',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return true;
    } catch (e) {
      debugPrint("rejectWithdrawal Error: $e");
      return false;
    }
  }

  /// Admin Approve or Reject Withdrawal Request
  Future<void> updateWithdrawalStatus(
      WithdrawalRequestModel req, String newStatus, {String reason = ''}) async {
    if (newStatus == 'approved') {
      await approveWithdrawal(req);
    } else if (newStatus == 'rejected') {
      await rejectWithdrawal(req, reason);
    }
  }

  /// Admin Manually Credit / Add Money to Any User's Wallet (supports UID or Email!)
  Future<bool> adminCreditUserWallet(
      String targetUserId, double amount, String reason) async {
    final res = await adminCreditUserWalletOrEmail(targetUserId, amount, reason);
    return (res['success'] as bool?) ?? false;
  }

  /// Admin Manually Credit / Add Money to Any User's Wallet (resolves either UID or Email!)
  Future<Map<String, dynamic>> adminCreditUserWalletOrEmail(
      String targetInput, double amount, String reason) async {
    final cleanInput = targetInput.trim();
    if (cleanInput.isEmpty || amount <= 0) {
      return {'success': false, 'message': 'Please enter a valid User ID or Email and Amount.'};
    }

    try {
      String resolvedUserId = cleanInput;
      String userEmail = '';

      // If targetInput contains '@', resolve email to UID from Firestore
      if (cleanInput.contains('@')) {
        final emailLower = cleanInput.toLowerCase();

        // 1. Search in 'wallets' collection
        final walletQuery = await _db
            .collection('wallets')
            .where('userEmail', isEqualTo: emailLower)
            .limit(1)
            .get();

        if (walletQuery.docs.isNotEmpty) {
          resolvedUserId = walletQuery.docs.first.id;
          userEmail = emailLower;
        } else {
          // 2. Search in 'withdrawals' collection
          final withdrawalQuery = await _db
              .collection('withdrawals')
              .where('userEmail', isEqualTo: emailLower)
              .limit(1)
              .get();

          if (withdrawalQuery.docs.isNotEmpty) {
            resolvedUserId = (withdrawalQuery.docs.first.data()['userId'] as String?) ?? '';
            userEmail = emailLower;
          } else {
            // 3. Search in 'users' collection
            final usersQuery = await _db
                .collection('users')
                .where('email', isEqualTo: emailLower)
                .limit(1)
                .get();

            if (usersQuery.docs.isNotEmpty) {
              resolvedUserId = usersQuery.docs.first.id;
              userEmail = emailLower;
            }
          }
        }

        if (resolvedUserId.isEmpty || resolvedUserId.contains('@')) {
          return {
            'success': false,
            'message': 'No user account found matching email: $cleanInput'
          };
        }
      }

      // Perform credit transaction to resolvedUserId
      final userWalletRef = _db.collection('wallets').doc(resolvedUserId);
      final doc = await userWalletRef.get();
      final currentBal = (doc.data()?['balance'] as num?)?.toDouble() ?? 0.0;

      final updateData = <String, dynamic>{
        'userId': resolvedUserId,
        'balance': currentBal + amount,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (userEmail.isNotEmpty) {
        updateData['userEmail'] = userEmail;
      }

      await userWalletRef.set(updateData, SetOptions(merge: true));

      final txId = DateTime.now().millisecondsSinceEpoch.toString();
      await userWalletRef.collection('transactions').doc(txId).set({
        'id': txId,
        'userId': resolvedUserId,
        'amount': amount,
        'type': 'admin_credit',
        'title': 'Admin Balance Credit',
        'description': reason.isNotEmpty ? reason : 'Credited by Admin',
        'status': 'success',
        'createdAt': FieldValue.serverTimestamp(),
      });

      return {
        'success': true,
        'message': 'Successfully added ₹${amount.toStringAsFixed(2)} to User (ID: $resolvedUserId)!',
        'userId': resolvedUserId,
      };
    } catch (e) {
      debugPrint("adminCreditUserWallet Error: $e");
      return {'success': false, 'message': 'Failed to credit wallet: $e'};
    }
  }
}
