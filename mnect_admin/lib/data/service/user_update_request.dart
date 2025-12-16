// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:mnect_admin/data/models/user_update_request.dart';

// class UserUpdateRequestService {
//   final FirebaseFirestore _firestore;
//   final FirebaseAuth _auth;

//   UserUpdateRequestService({
//     FirebaseFirestore? firestore,
//     FirebaseAuth? auth,
//   })  : _firestore = firestore ?? FirebaseFirestore.instance,
//         _auth = auth ?? FirebaseAuth.instance;

//   CollectionReference<Map<String, dynamic>> get _col =>
//       _firestore.collection('userUpdateRequests');

//   CollectionReference<Map<String, dynamic>> get _usersCol =>
//       _firestore.collection('users');

//   CollectionReference<Map<String, dynamic>> get _artistsCol =>
//       _firestore.collection('artists');

//   String _currentAdminId() {
//     final uid = _auth.currentUser?.uid;
//     if (uid == null) {
//       throw Exception('No admin logged in');
//     }
//     return uid;
//   }

//   /// Stream tất cả request (dùng nếu cần)
//   Stream<List<UserUpdateRequestModel>> streamAllRequests() {
//     return _col.orderBy('createdAt', descending: true).snapshots().map(
//           (snap) => snap.docs
//               .map((d) => UserUpdateRequestModel.fromFirestore(d))
//               .toList(),
//         );
//   }

//   /// Stream riêng request upgrade-artist, thường chỉ pending
//   Stream<List<UserUpdateRequestModel>> streamUpgradeArtistRequests({
//     String statusFilter = 'pending', // hoặc 'all'
//   }) {
//     Query<Map<String, dynamic>> q =
//         _col.where('type', isEqualTo: 'upgrade-artist');

//     if (statusFilter != 'all') {
//       q = q.where('status', isEqualTo: statusFilter);
//     }

//     return q.orderBy('createdAt', descending: true).snapshots().map(
//           (snap) => snap.docs
//               .map((d) => UserUpdateRequestModel.fromFirestore(d))
//               .toList(),
//         );
//   }

//   /// Helper slugify đơn giản: "BLACKPINK World" -> "blackpink-world"
//   String _slugify(String input) {
//     var s = input.trim().toLowerCase();
//     // bỏ dấu cơ bản: bạn có thể thay bằng package không dấu, nhưng tạm simple
//     const accents = 'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡ'
//         'ùúụủũưừứựửữỳýỵỷỹđ';
//     const without = 'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiioooooooooooooooo'
//         'uuuuuuuuuuuyyyyyd';

//     for (int i = 0; i < accents.length; i++) {
//       s = s.replaceAll(accents[i], without[i]);
//     }

//     s = s.replaceAll(RegExp(r'[^a-z0-9]+'), '-');
//     s = s.replaceAll(RegExp(r'-+'), '-');
//     s = s.replaceAll(RegExp(r'^-|-$'), '');
//     if (s.isEmpty) {
//       s = 'artist';
//     }
//     return s;
//   }

//   /// Approve request profile (type=profile) – optional, dùng sau
//   Future<void> approveProfileUpdate(
//     UserUpdateRequestModel req,
//   ) async {
//     if (req.type != UserUpdateRequestType.profile) {
//       throw Exception('Not a profile request');
//     }
//     if (req.userId.isEmpty) {
//       throw Exception('userId is missing');
//     }

//     final adminId = _currentAdminId();

//     final userRef = _usersCol.doc(req.userId);
//     final reqRef = _col.doc(req.id);

//     final batch = _firestore.batch();

//     batch.update(userRef, {
//       if (req.newDisplayName != null) 'fullname': req.newDisplayName,
//       if (req.newAvatarUrl != null) 'avatarUrl': req.newAvatarUrl,
//       if (req.newRole != null) 'role': req.newRole,
//       // 'updatedAt': FieldValue.serverTimestamp(),
//     });

//     batch.update(reqRef, {
//       'status': 'approved',
//       // 'processedAt': FieldValue.serverTimestamp(),
//       // 'processedBy': adminId,
//     });

//     await batch.commit();
//   }

//   /// Approve request upgrade-artist:
//   /// - tạo artist
//   /// - set users/{uid}.role='artist', artistId
//   /// - update request
//   Future<void> approveUpgradeToArtist(
//     UserUpdateRequestModel req,
//   ) async {
//     if (req.type != UserUpdateRequestType.upgradeArtist) {
//       throw Exception('Not an upgrade-artist request');
//     }
//     if (req.userId.isEmpty) {
//       throw Exception('userId is missing');
//     }

//     final adminId = _currentAdminId();

//     final userRef = _usersCol.doc(req.userId);
//     final userSnap = await userRef.get();
//     if (!userSnap.exists) {
//       throw Exception('User not found');
//     }
//     final userData = userSnap.data()!;

//     // artistId
//     String artistId;
//     if (req.desiredArtistSlug != null &&
//         req.desiredArtistSlug!.trim().isNotEmpty) {
//       artistId = req.desiredArtistSlug!.trim();
//     } else if (req.desiredArtistName != null &&
//         req.desiredArtistName!.trim().isNotEmpty) {
//       artistId = _slugify(req.desiredArtistName!);
//     } else {
//       artistId = 'artist-${req.userId.substring(0, 6)}';
//     }

//     final artistRef = _artistsCol.doc(artistId);
//     final reqRef = _col.doc(req.id);

//     final name = req.desiredArtistName ??
//         userData['fullname'] as String? ??
//         userData['displayName'] as String? ??
//         'Artist';

//     final avatarUrl =
//         req.artistAvatarUrl ?? userData['avatarUrl'] as String? ?? '';
//     final coverUrl = req.artistCoverUrl ?? '';
//     final bio = req.artistBio ?? '';

//     final batch = _firestore.batch();

//     batch.set(
//         artistRef,
//         {
//           'name': name,
//           'avatarUrl': avatarUrl,
//           'coversUrl': coverUrl,
//           'bio': bio,
//           'followers': 0,
//           'ownerUserId': req.userId,
//           'status': 'approved',
//           'createdAt': FieldValue.serverTimestamp(),
//           // 'updatedAt': FieldValue.serverTimestamp(),
//         },
//         SetOptions(merge: true));

//     batch.update(userRef, {
//       'role': 'artist',
//       'artistId': artistId,
//       // 'updatedAt': FieldValue.serverTimestamp(),
//     });

//     batch.update(reqRef, {
//       'status': 'approved',
//       // 'processedAt': FieldValue.serverTimestamp(),
//       // 'processedBy': adminId,
//       'finalArtistId': artistId,
//     });

//     await batch.commit();
//   }

//   Future<void> rejectRequest(
//     UserUpdateRequestModel req, {
//     String? reason,
//   }) async {
//     final adminId = _currentAdminId();

//     final reqRef = _col.doc(req.id);

//     await reqRef.update({
//       'status': 'rejected',
//       // 'processedAt': FieldValue.serverTimestamp(),
//       // 'processedBy': adminId,
//       if (reason != null && reason.isNotEmpty) 'rejectReason': reason,
//     });
//   }
// }
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mnect_admin/data/models/user_update_request.dart';

class UserUpdateRequestService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  UserUpdateRequestService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _col =>
      _firestore.collection('userUpdateRequests');

  String? _currentAdminId() => _auth.currentUser?.uid;

  Stream<List<UserUpdateRequestModel>> streamUpgradeArtistRequests({
    String? statusFilter,
  }) {
    Query<Map<String, dynamic>> q = _col;
    if (statusFilter != null) {
      q = q.where('status', isEqualTo: statusFilter);
    }

    return q.orderBy('createdAt', descending: true).snapshots().map((snap) =>
        snap.docs.map((d) => UserUpdateRequestModel.fromDoc(d)).toList());
  }

  /// Approve: tạo artists doc + update user + update request
  Future<void> approveUpgradeToArtist(
    UserUpdateRequestModel req,
  ) async {
    if (req.userId.isEmpty) {
      throw Exception('userId is missing');
    }

    final adminId = _currentAdminId();

    final usersCol = _firestore.collection('users');
    final artistsCol = _firestore.collection('artists');

    final userRef = usersCol.doc(req.userId);
    final userSnap = await userRef.get();
    if (!userSnap.exists) {
      throw Exception('User not found');
    }

    final userData = userSnap.data() ?? {};
    final String userName = (userData['fullname'] ??
            userData['displayName'] ??
            userData['email'] ??
            'Unknown artist')
        .toString();
    final String userAvatar = (userData['avatarUrl'] ?? '') as String;

    // Tạo slug từ tên user (ví dụ: "Black Pink" -> "black-pink")
    String baseId = _slugify(userName);
    if (baseId.isEmpty) baseId = req.userId.substring(0, 8);

    String artistId = baseId;
    int attempt = 1;
    while ((await artistsCol.doc(artistId).get()).exists) {
      artistId = '$baseId-$attempt';
      attempt++;
    }

    final artistRef = artistsCol.doc(artistId);
    final requestRef = _col.doc(req.id);

    final batch = _firestore.batch();

    batch.set(
        artistRef,
        {
          'name': userName,
          'avatarUrl': userAvatar.isNotEmpty ? userAvatar : req.artistAvatarUrl,
          'coversUrl': req.artistCoversUrl,
          'bio': req.artistsBio,
          'followers': 0,
          'ownerUserId': req.userId,
          'status': 'approved',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true));

    batch.update(userRef, {
      'role': 'artist',
      'artistId': artistId,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    batch.update(requestRef, {
      'status': 'approved',
      'updatedAt': FieldValue.serverTimestamp(),
      if (adminId != null) 'processedBy': adminId,
      // 'processedAt': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  Future<void> rejectRequest(
    UserUpdateRequestModel req, {
    String? reason,
  }) async {
    final reqRef = _col.doc(req.id);

    await reqRef.update({
      'status': 'rejected',
      'updatedAt': FieldValue.serverTimestamp(),
      if (reason != null && reason.isNotEmpty) 'rejectReason': reason,
    });
  }

  /// Helper: đổi tên thành slug đơn giản
  String _slugify(String input) {
    final lower = input.toLowerCase().trim();
    final withoutSpaces = lower.replaceAll(RegExp(r'\s+'), '-');
    final cleaned = withoutSpaces.replaceAll(RegExp(r'[^a-z0-9\-]'), '');
    return cleaned;
  }
}
