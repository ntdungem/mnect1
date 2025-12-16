import 'package:cloud_firestore/cloud_firestore.dart';

class ArtistUpdateRequestModel {
  final String id;
  final String artistId;
  final String userId;
  final String? newAvatarUrl;
  final String? newCoversUrl;
  final String? newBio;
  final String? newName;

  /// pending | approved | rejected
  final String status;
  final String? rejectReason;

  ArtistUpdateRequestModel({
    required this.id,
    required this.artistId,
    required this.userId,
    this.newCoversUrl,
    this.newAvatarUrl,
    this.newBio,
    required this.status,
    this.rejectReason,
    this.newName,
  });

  factory ArtistUpdateRequestModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return ArtistUpdateRequestModel(
      id: doc.id,
      artistId: data['artistId'] as String? ?? '',
      userId: data['userId'] as String? ?? '',
      newCoversUrl: data['newCoversUrl'] as String?,
      newAvatarUrl: data['newAvatarUrl'] as String?,
      newBio: data['newBio'] as String?,
      status: data['status'] as String? ?? 'pending',
      rejectReason: data['rejectReason'] as String?,
      newName: data['newName'] as String?,

    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'artistId': artistId,
      'userId': userId,
      'newCoversUrl': newCoversUrl,
      'newAvatarUrl': newAvatarUrl,
      'newBio': newBio,
      'status': status,
      'rejectReason': rejectReason,
      'newName' : newName,
    };
  }

  bool get isPending => status == 'pending';
  bool get isApproved => status == 'approved';
  bool get isRejected => status == 'rejected';
}
