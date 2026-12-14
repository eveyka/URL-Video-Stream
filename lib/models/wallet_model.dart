DateTime? _parseIsoDate(dynamic raw) {
  if (raw is DateTime) return raw;
  if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
  if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
  return null;
}

class WalletModel {
  final String userId;
  final String userEmail;
  final double balance;
  final double totalEarnings;
  final double totalWithdrawn;
  final DateTime updatedAt;

  WalletModel({
    required this.userId,
    this.userEmail = '',
    this.balance = 0.0,
    this.totalEarnings = 0.0,
    this.totalWithdrawn = 0.0,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'userEmail': userEmail,
      'balance': balance,
      'totalEarnings': totalEarnings,
      'totalWithdrawn': totalWithdrawn,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory WalletModel.fromMap(Map<String, dynamic>? map, String userId) {
    if (map == null) {
      return WalletModel(userId: userId, updatedAt: DateTime.now());
    }
    return WalletModel(
      userId: (map['userId'] as String?)?.isNotEmpty == true ? map['userId'] as String : userId,
      userEmail: map['userEmail'] as String? ?? '',
      balance: (map['balance'] as num?)?.toDouble() ?? 0.0,
      totalEarnings: (map['totalEarnings'] as num?)?.toDouble() ?? 0.0,
      totalWithdrawn: (map['totalWithdrawn'] as num?)?.toDouble() ?? 0.0,
      updatedAt: _parseIsoDate(map['updatedAt']) ?? DateTime.now(),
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
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory WalletTransactionModel.fromMap(Map<String, dynamic> map, String docId) {
    return WalletTransactionModel(
      id: (map['id'] as String?)?.isNotEmpty == true ? map['id'] as String : docId,
      userId: map['userId'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      type: map['type'] as String? ?? 'topup',
      title: map['title'] as String? ?? 'Transaction',
      description: map['description'] as String? ?? '',
      status: map['status'] as String? ?? 'success',
      createdAt: _parseIsoDate(map['createdAt']) ?? DateTime.now(),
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
      'createdAt': createdAt.toIso8601String(),
      'processedAt': processedAt?.toIso8601String(),
    };
  }

  factory WithdrawalRequestModel.fromMap(Map<String, dynamic> map, String docId) {
    return WithdrawalRequestModel(
      id: (map['id'] as String?)?.isNotEmpty == true ? map['id'] as String : docId,
      userId: map['userId'] as String? ?? '',
      userName: map['userName'] as String? ?? 'User',
      userEmail: map['userEmail'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
      upiId: map['upiId'] as String? ?? '',
      bankDetails: map['bankDetails'] as String? ?? '',
      accountHolderName: map['accountHolderName'] as String? ?? '',
      bankName: map['bankName'] as String? ?? '',
      accountNumber: map['accountNumber'] as String? ?? '',
      ifscCode: map['ifscCode'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      rejectionReason: map['rejectionReason'] as String? ?? '',
      createdAt: _parseIsoDate(map['createdAt']) ?? DateTime.now(),
      processedAt: _parseIsoDate(map['processedAt']),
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
