import 'package:cloud_firestore/cloud_firestore.dart';

class WalletModel {
  final String userId;
  final double balance;
  final double totalEarnings;
  final double totalWithdrawn;
  final DateTime updatedAt;

  WalletModel({
    required this.userId,
    this.balance = 0.0,
    this.totalEarnings = 0.0,
    this.totalWithdrawn = 0.0,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'balance': balance,
      'totalEarnings': totalEarnings,
      'totalWithdrawn': totalWithdrawn,
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory WalletModel.fromMap(Map<String, dynamic>? map, String userId) {
    if (map == null) {
      return WalletModel(userId: userId, updatedAt: DateTime.now());
    }
    DateTime parsedDate;
    if (map['updatedAt'] is Timestamp) {
      parsedDate = (map['updatedAt'] as Timestamp).toDate();
    } else {
      parsedDate = DateTime.now();
    }

    return WalletModel(
      userId: userId,
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      totalEarnings: (map['totalEarnings'] as num?)?.toDouble() ?? 0.0,
      totalWithdrawn: (map['totalWithdrawn'] as num?)?.toDouble() ?? 0.0,
      updatedAt: parsedDate,
    );
  }
}

class WalletTransactionModel {
  final String id;
  final String userId;
  final double amount;
  final String type; // 'topup', 'purchase', 'sale_earning', 'withdrawal', 'admin_credit'
  final String title;
  final String description;
  final String status; // 'success', 'pending', 'rejected'
  final DateTime createdAt;

  WalletTransactionModel({
    required this.id,
    required this.userId,
    required this.amount,
    required this.type,
    required this.title,
    this.description = '',
    this.status = 'success',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'amount': amount,
      'type': type,
      'title': title,
      'description': description,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory WalletTransactionModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parsedDate;
    if (map['createdAt'] is Timestamp) {
      parsedDate = (map['createdAt'] as Timestamp).toDate();
    } else {
      parsedDate = DateTime.now();
    }

    return WalletTransactionModel(
      id: docId,
      userId: map['userId'] ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      type: map['type'] ?? 'topup',
      title: map['title'] ?? 'Transaction',
      description: map['description'] ?? '',
      status: map['status'] ?? 'success',
      createdAt: parsedDate,
    );
  }

  String get formattedDate {
    return "${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year} ${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}";
  }
}

class WithdrawalRequestModel {
  final String id;
  final String userId;
  final String userName;
  final String userEmail;
  final double amount;
  final String upiId;
  final String bankDetails;
  final String accountHolderName;
  final String bankName;
  final String accountNumber;
  final String ifscCode;
  final String status; // 'pending', 'approved', 'rejected'
  final String rejectionReason;
  final DateTime createdAt;
  final DateTime? processedAt;

  WithdrawalRequestModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userEmail,
    required this.amount,
    required this.upiId,
    this.bankDetails = '',
    this.accountHolderName = '',
    this.bankName = '',
    this.accountNumber = '',
    this.ifscCode = '',
    this.status = 'pending',
    this.rejectionReason = '',
    required this.createdAt,
    this.processedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'userName': userName,
      'userEmail': userEmail,
      'amount': amount,
      'upiId': upiId,
      'bankDetails': bankDetails,
      'accountHolderName': accountHolderName,
      'bankName': bankName,
      'accountNumber': accountNumber,
      'ifscCode': ifscCode,
      'status': status,
      'rejectionReason': rejectionReason,
      'createdAt': Timestamp.fromDate(createdAt),
      'processedAt': processedAt != null ? Timestamp.fromDate(processedAt!) : null,
    };
  }

  factory WithdrawalRequestModel.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parsedCreatedAt;
    if (map['createdAt'] is Timestamp) {
      parsedCreatedAt = (map['createdAt'] as Timestamp).toDate();
    } else {
      parsedCreatedAt = DateTime.now();
    }

    DateTime? parsedProcessedAt;
    if (map['processedAt'] is Timestamp) {
      parsedProcessedAt = (map['processedAt'] as Timestamp).toDate();
    }

    return WithdrawalRequestModel(
      id: docId,
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? 'User',
      userEmail: map['userEmail'] ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      upiId: map['upiId'] ?? '',
      bankDetails: map['bankDetails'] ?? '',
      accountHolderName: map['accountHolderName'] ?? '',
      bankName: map['bankName'] ?? '',
      accountNumber: map['accountNumber'] ?? '',
      ifscCode: map['ifscCode'] ?? '',
      status: map['status'] ?? 'pending',
      rejectionReason: map['rejectionReason'] ?? '',
      createdAt: parsedCreatedAt,
      processedAt: parsedProcessedAt,
    );
  }

  double get platformFee => amount * 0.15;
  double get netReceived => amount * 0.85;

  String get formattedPayoutTarget {
    if (upiId.isNotEmpty) {
      return "UPI: $upiId";
    } else if (accountNumber.isNotEmpty) {
      return "$bankName ($accountNumber)";
    } else if (bankDetails.isNotEmpty) {
      return bankDetails;
    }
    return "N/A";
  }

  String get formattedDate {
    return "${createdAt.day.toString().padLeft(2, '0')}/${createdAt.month.toString().padLeft(2, '0')}/${createdAt.year} ${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}";
  }
}
