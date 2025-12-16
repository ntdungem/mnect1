
// import 'package:cloud_firestore/cloud_firestore.dart';

// enum UserUpdateRequestType {
//   profile,
//   upgradeArtist,
// }

// class UserUpdateRequestModel {
//   final String id;
//   final String userId;

//   final UserUpdateRequestType type;
//   final String status; // pending | approved | rejected

//   final DateTime? createdAt;
//   // final DateTime? processedAt;
//   // final String? processedBy;
//   final String? rejectReason;

//   // profile fields
//   final String? currentDisplayName;
//   final String? newDisplayName;
//   final String? currentAvatarUrl;
//   final String? newAvatarUrl;
//   final String? currentRole;
//   final String? newRole;

//   // upgrade-artist fields
//   final String? desiredArtistName;
//   final String? desiredArtistSlug;
//   final String? artistAvatarUrl;
//   final String? artistCoverUrl;
//   final String? artistBio;
//   final String? noteFromUser;
//   final String? finalArtistId;

//   UserUpdateRequestModel({
//     required this.id,
//     required this.userId,
//     required this.type,
//     required this.status,
//     this.createdAt,
//     // this.processedAt,
//     // this.processedBy,
//     this.rejectReason,
//     this.currentDisplayName,
//     this.newDisplayName,
//     this.currentAvatarUrl,
//     this.newAvatarUrl,
//     this.currentRole,
//     this.newRole,
//     this.desiredArtistName,
//     this.desiredArtistSlug,
//     this.artistAvatarUrl,
//     this.artistCoverUrl,
//     this.artistBio,
//     this.noteFromUser,
//     this.finalArtistId,
//   });

//   factory UserUpdateRequestModel.fromFirestore(
//     DocumentSnapshot<Map<String, dynamic>> doc,
//   ) {
//     final data = doc.data() ?? {};

//     final typeStr = data['type'] as String? ?? 'profile';
//     final t = typeStr == 'upgrade-artist'
//         ? UserUpdateRequestType.upgradeArtist
//         : UserUpdateRequestType.profile;

//     return UserUpdateRequestModel(
//       id: doc.id,
//       userId: data['userId'] as String? ?? '',
//       type: t,
//       status: data['status'] as String? ?? 'pending',
//       createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
//       // processedAt: (data['processedAt'] as Timestamp?)?.toDate(),
//       // processedBy: data['processedBy'] as String?,
//       rejectReason: data['rejectReason'] as String?,
//       currentDisplayName: data['currentDisplayName'] as String?,
//       newDisplayName: data['newDisplayName'] as String?,
//       currentAvatarUrl: data['currentAvatarUrl'] as String?,
//       newAvatarUrl: data['newAvatarUrl'] as String?,
//       currentRole: data['currentRole'] as String?,
//       newRole: data['newRole'] as String?,
//       desiredArtistName: data['desiredArtistName'] as String?,
//       desiredArtistSlug: data['desiredArtistSlug'] as String?,
//       artistAvatarUrl: data['artistAvatarUrl'] as String?,
//       artistCoverUrl: data['artistCoverUrl'] as String?,
//       artistBio: data['artistBio'] as String?,
//       noteFromUser: data['noteFromUser'] as String?,
//       finalArtistId: data['finalArtistId'] as String?,
//     );
//   }

//   Map<String, dynamic> toFirestore() {
//     String typeStr;
//     switch (type) {
//       case UserUpdateRequestType.profile:
//         typeStr = 'profile';
//         break;
//       case UserUpdateRequestType.upgradeArtist:
//         typeStr = 'upgrade-artist';
//         break;
//     }

//     return {
//       'userId': userId,
//       'type': typeStr,
//       'status': status,
//       if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
//       // if (processedAt != null) 'processedAt': Timestamp.fromDate(processedAt!),
//       // 'processedBy': processedBy,
//       'rejectReason': rejectReason,
//       'currentDisplayName': currentDisplayName,
//       'newDisplayName': newDisplayName,
//       'currentAvatarUrl': currentAvatarUrl,
//       'newAvatarUrl': newAvatarUrl,
//       'currentRole': currentRole,
//       'newRole': newRole,
//       'desiredArtistName': desiredArtistName,
//       'desiredArtistSlug': desiredArtistSlug,
//       'artistAvatarUrl': artistAvatarUrl,
//       'artistCoverUrl': artistCoverUrl,
//       'artistBio': artistBio,
//       'noteFromUser': noteFromUser,
//       'finalArtistId': finalArtistId,
//     };
//   }
// }
import 'package:cloud_firestore/cloud_firestore.dart';

class UserUpdateRequestModel {
  final String id;
  final String userId;
  final String currentRole;
  final String newRole;
  final String artistAvatarUrl;
  final String artistCoversUrl;
  final String artistsBio;
  final String status; // pending / approved / rejected
  final String? rejectReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  UserUpdateRequestModel({
    required this.id,
    required this.userId,
    required this.currentRole,
    required this.newRole,
    required this.artistAvatarUrl,
    required this.artistCoversUrl,
    required this.artistsBio,
    required this.status,
    this.rejectReason,
    this.createdAt,
    this.updatedAt,
  });

  factory UserUpdateRequestModel.fromDoc(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    return UserUpdateRequestModel(
      id: doc.id,
      userId: (data['userId'] ?? '') as String,
      currentRole: (data['currentRole'] ?? '') as String,
      newRole: (data['newRole'] ?? '') as String,
      artistAvatarUrl: (data['artistAvatarUrl'] ?? '') as String,
      artistCoversUrl: (data['artistCoversUrl'] ?? '') as String,
      artistsBio: (data['artistsBio'] ?? '') as String,
      status: (data['status'] ?? 'pending') as String,
      rejectReason: data['rejectReason'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}

