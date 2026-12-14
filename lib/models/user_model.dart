class UserModel {
  final String uid;
  final String email;
  final String displayName;
  final String photoUrl;
  final String role;
  final bool isGuest;
  final List<String> pinnedTvChannels;
  final List<String> pinnedHomeChannels;
  final DateTime createdAt;

  UserModel({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.photoUrl,
    this.role = 'user',
    this.isGuest = false,
    this.pinnedTvChannels = const [],
    this.pinnedHomeChannels = const [],
    required this.createdAt,
  });

  bool get isAdmin => role == 'admin';

  UserModel copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? role,
    bool? isGuest,
    List<String>? pinnedTvChannels,
    List<String>? pinnedHomeChannels,
    DateTime? createdAt,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      isGuest: isGuest ?? this.isGuest,
      pinnedTvChannels: pinnedTvChannels ?? this.pinnedTvChannels,
      pinnedHomeChannels: pinnedHomeChannels ?? this.pinnedHomeChannels,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'displayName': displayName,
      'photoUrl': photoUrl,
      'role': role,
      'isGuest': isGuest,
      'pinnedTvChannels': pinnedTvChannels,
      'pinnedHomeChannels': pinnedHomeChannels,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      displayName: map['displayName']?.toString() ?? 'User',
      photoUrl: map['photoUrl']?.toString() ?? '',
      role: map['role']?.toString() ?? 'user',
      isGuest: map['isGuest'] == true || map['isGuest'] == 1,
      pinnedTvChannels: (map['pinnedTvChannels'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      pinnedHomeChannels: (map['pinnedHomeChannels'] as List?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      createdAt: map['createdAt'] != null
          ? DateTime.tryParse(map['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }
}
