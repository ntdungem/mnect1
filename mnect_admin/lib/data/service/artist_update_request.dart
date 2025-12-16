import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/artist_update_request.dart';

class ArtistUpdateRequestService {
  final FirebaseFirestore _firestore;

  ArtistUpdateRequestService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _requestsCol =>
      _firestore.collection('artistUpdateRequests');

  CollectionReference<Map<String, dynamic>> get _artistsCol =>
      _firestore.collection('artists');

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _firestore.collection('users');

  /// Stream danh sách request pending
  Stream<List<ArtistUpdateRequestModel>> streamPendingRequests() {
    return _requestsCol.where('status', isEqualTo: 'pending').snapshots().map(
      (snapshot) {
        return snapshot.docs
            .map((doc) => ArtistUpdateRequestModel.fromFirestore(doc))
            .toList();
      },
    );
  }

  /// Approve: cập nhật artists + request trong 1 transaction
  // Future<void> approveRequest({
  //   required ArtistUpdateRequestModel request,
  //   required String adminUid,
  // }) async {
  //   final artistRef = _artistsCol.doc(request.artistId);
  //   final requestRef = _requestsCol.doc(request.id);

  //   await _firestore.runTransaction((txn) async {
  //     final artistSnap = await txn.get(artistRef);
  //     if (!artistSnap.exists) {
  //       throw Exception('Artist not found: ${request.artistId}');
  //     }
  //     final artistData = artistSnap.data() ?? <String, dynamic>{};
  //     final ownerUserId = artistData['ownerUserId'] as String?;

  //     final Map<String, dynamic> artistUpdates = {};
  //     if (request.newAvatarUrl != null) {
  //       artistUpdates['avatarUrl'] = request.newAvatarUrl;
  //     }
  //     if (request.newName != null) {
  //       artistUpdates['name'] = request.newName;
  //     }
  //     if (request.newCoversUrl != null) {
  //       artistUpdates['coversUrl'] = request.newCoversUrl;
  //     }
  //     if (request.newBio != null) {
  //       artistUpdates['bio'] = request.newBio;
  //     }
  //     if (artistUpdates.isNotEmpty) {
  //       txn.update(artistRef, artistUpdates);
  //     }
  //     if (request.newName != null &&
  //         ownerUserId != null &&
  //         ownerUserId.isNotEmpty) {
  //       final userRef = _usersCol.doc(ownerUserId);

  //       final userSnap = await txn.get(userRef);
  //       if (userSnap.exists) {
  //         txn.update(userRef, {
  //           'fullname': request.newName, // đúng key theo ảnh users của bạn
  //           'updatedAt': FieldValue.serverTimestamp(),
  //         });
  //       } else {
  //         // nếu bạn muốn strict: throw để dev biết thiếu user
  //         // throw Exception('Owner user not found: $ownerUserId');
  //       }

  //       txn.update(requestRef, {
  //         'status': 'approved',
  //         'rejectReason': null,
  //       });
  //     }
  //   });
  // }
  // Future<void> approveRequest({
  //   required ArtistUpdateRequestModel request,
  //   required String adminUid,
  // }) async {
  //   final artistRef = _artistsCol.doc(request.artistId);
  //   final requestRef = _requestsCol.doc(request.id);

  //   await _firestore.runTransaction((txn) async {
  //     final artistSnap = await txn.get(artistRef);
  //     if (!artistSnap.exists) {
  //       throw Exception('Artist not found: ${request.artistId}');
  //     }

  //     final artistData = artistSnap.data() ?? <String, dynamic>{};
  //     final ownerUserId = artistData['ownerUserId'] as String?;

  //     // 1) Update artist fields (nếu có)
  //     final Map<String, dynamic> artistUpdates = {};
  //     if (request.newAvatarUrl != null && request.newAvatarUrl!.isNotEmpty) {
  //       artistUpdates['avatarUrl'] = request.newAvatarUrl;
  //     }
  //     if (request.newName != null && request.newName!.isNotEmpty) {
  //       artistUpdates['name'] = request.newName;
  //     }
  //     if (request.newCoversUrl != null && request.newCoversUrl!.isNotEmpty) {
  //       artistUpdates['coversUrl'] = request.newCoversUrl;
  //     }
  //     if (request.newBio != null && request.newBio!.isNotEmpty) {
  //       artistUpdates['bio'] = request.newBio;
  //     }

  //     if (artistUpdates.isNotEmpty) {
  //       artistUpdates['updatedAt'] = FieldValue.serverTimestamp();
  //       txn.update(artistRef, artistUpdates);
  //     }

  //     // 2) Đồng bộ fullname của user (chỉ khi đổi name + có ownerUserId)
  //     if (request.newName != null &&
  //         request.newName!.isNotEmpty &&
  //         ownerUserId != null &&
  //         ownerUserId.isNotEmpty) {
  //       final userRef = _usersCol.doc(ownerUserId);
  //       final userSnap = await txn.get(userRef);
  //       if (userSnap.exists) {
  //         txn.update(userRef, {
  //           'fullname': request.newName,
  //           'updatedAt': FieldValue.serverTimestamp(),
  //         });
  //       }
  //     }

  //     // 3) LUÔN update request => approved
  //     txn.update(requestRef, {
  //       'status': 'approved',
  //       'rejectReason': null,
  //       // 'approvedBy': adminUid,
  //       // 'approvedAt': FieldValue.serverTimestamp(),
  //     });
  //   });
  // }
  Future<void> approveRequest({
    required ArtistUpdateRequestModel request,
    required String adminUid,
  }) async {
    final artistRef = _artistsCol.doc(request.artistId);
    final requestRef = _requestsCol.doc(request.id);

    await _firestore.runTransaction((txn) async {
      final artistSnap = await txn.get(artistRef);
      if (!artistSnap.exists) {
        throw Exception('Artist not found: ${request.artistId}');
      }

      final artistData = artistSnap.data() ?? <String, dynamic>{};
      final ownerUserId = (artistData['ownerUserId'] as String?)?.trim();

      // 1) Update artists
      final Map<String, dynamic> artistUpdates = {};

      if (request.newAvatarUrl != null) {
        artistUpdates['avatarUrl'] = request.newAvatarUrl;
      }
      if (request.newName != null) {
        artistUpdates['name'] = request.newName;
      }
      if (request.newCoversUrl != null) {
        artistUpdates['coversUrl'] = request.newCoversUrl;
      }
      if (request.newBio != null) {
        artistUpdates['bio'] = request.newBio;
      }

      if (artistUpdates.isNotEmpty) {
        txn.update(artistRef, artistUpdates);
      }

      // 2) Sync users.fullname nếu có newName
      // if (request.newName != null &&
      //     ownerUserId != null &&
      //     ownerUserId.isNotEmpty) {
      //   final userRef = _usersCol.doc(ownerUserId);
      //   final userSnap = await txn.get(userRef);

      //   if (userSnap.exists) {
      //     txn.update(userRef, {
      //       'fullname': request.newName, // đúng key theo DB bạn
      //       'updatedAt': FieldValue.serverTimestamp(),
      //     });
      //   }
      // }
      if (request.newName != null &&
          ownerUserId != null &&
          ownerUserId.isNotEmpty) {
        final userRef = _usersCol.doc(ownerUserId);

        txn.set(
            userRef,
            {
              'fullname': request.newName,
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true));
      }

      // 3) LUÔN update request status (đây là chỗ bạn đang đặt sai)
      txn.update(requestRef, {
        'status': 'approved',
        'rejectReason': null,
        // 'approvedAt': FieldValue.serverTimestamp(),
        // 'approvedBy': adminUid,
      });
    });
  }



  /// Reject: chỉ update request
  Future<void> rejectRequest({
    required ArtistUpdateRequestModel request,
    required String adminUid,
    String? reason,
  }) async {
    final requestRef = _requestsCol.doc(request.id);

    await requestRef.update({
      'status': 'rejected',
      'rejectReason': reason,
    });
  }
}
