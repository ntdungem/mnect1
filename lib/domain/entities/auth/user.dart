
class UserEntity {
  final String userId;
  final String fullname;
  final String email;
  final String? avatarUrl;
  final String role;
  final int balance;
  final String? artistId;
  final List<String> followedArtistIds;

  UserEntity({
    required this.userId,
    required this.fullname,
    required this.email,
    this.avatarUrl,
    required this.role,
    required this.balance,
    this.artistId,
    this.followedArtistIds = const [],
  });

  factory UserEntity.fromMap(Map<String, dynamic> map) {
    final dynamic balanceRaw = map['balance'] ?? 0;
    int parsedBalance = 0;
    if (balanceRaw is int) {
      parsedBalance = balanceRaw;
    } else if (balanceRaw is num) {
      parsedBalance = balanceRaw.toInt();
    }

    final followedRaw = (map['followedArtistIds'] ?? const <dynamic>[]) as List;

    return UserEntity(
      userId: map['uid'] as String,
      fullname: (map['fullname'] ?? '') as String,
      email: (map['email'] ?? '') as String,
      avatarUrl: map['avatarUrl'] as String?,
      role: (map['role'] ?? 'user') as String,
      balance: parsedBalance,
      artistId: map['artistId'] as String?,
      followedArtistIds:
          followedRaw.map((e) => e.toString()).toList(growable: false),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': userId,
      'fullname': fullname,
      'email': email,
      'avatarUrl': avatarUrl,
      'role': role,
      'balance': balance,
      'artistId': artistId,
      'followedArtistIds': followedArtistIds,
    };
  }
}
