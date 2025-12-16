import 'package:cloud_firestore/cloud_firestore.dart';

class AppUserModel {
  final String id; // uid
  final String email;
  final String? displayName;
  final String? avatarUrl;
  final String role; // user | artist | admin
  final int balance; // ví
  // final bool isBanned;
  final DateTime? createdAt;
  // final DateTime? updatedAt;
  final String? artistId; // link sang artists/{id}


  AppUserModel({
    required this.id,
    required this.email,
    this.displayName,
    this.avatarUrl,
    required this.role,
    required this.balance,
    this.artistId,
    // required this.isBanned,
    this.createdAt,
    // this.updatedAt,
  });

  factory AppUserModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return AppUserModel(
      id: doc.id,
      email: data['email'] as String? ?? '',
      displayName: data['fullname'] as String?? '',
      avatarUrl: data['avatarUrl'] as String?,
      role: data['role'] as String? ?? 'user',
      artistId: data['artistId'] as String?,
      balance: (data['balance'] as num?)?.toInt() ?? 0,
      // isBanned: data['isBanned'] as bool? ?? false,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      // updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'role': role,
      'balance': balance,
      'artistId': artistId,
    //   'isBanned': isBanned,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    //   if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }
}
