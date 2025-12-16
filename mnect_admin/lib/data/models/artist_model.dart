import 'package:cloud_firestore/cloud_firestore.dart';

class ArtistModel {
  final String id;
  final String name;
  final String? avatarUrl;
  final String? coversUrl;
  final String? bio;
  final int followers;

  /// user sở hữu profile này (artist user)
  final String? ownerUserId;

  /// draft | pending | approved | rejected (tùy bạn đang lưu)
  final String status;

  ArtistModel({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.coversUrl,
    this.bio,
    required this.followers,
    this.ownerUserId,
    required this.status,
  });

  factory ArtistModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return ArtistModel(
      id: doc.id,
      name: data['name'] as String? ?? '',
      avatarUrl: data['avatarUrl'] as String?,
      coversUrl: data['coversUrl'] as String?,
      bio: data['bio'] as String?,
      followers: (data['followers'] as num?)?.toInt() ?? 0,
      ownerUserId: data['ownerUserId'] as String?,
      status: data['status'] as String? ?? 'approved',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'avatarUrl': avatarUrl,
      'coversUrl': coversUrl,
      'bio': bio,
      'followers': followers,
      'ownerUserId': ownerUserId,
      'status': status,
    };
  }
}
