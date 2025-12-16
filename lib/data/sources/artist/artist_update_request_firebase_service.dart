import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dartz/dartz.dart' show Either, Left, Right;

abstract class ArtistUpdateRequestFirebaseService {
  Future<Either> submitArtistUpdateRequest({
    required String artistId,
    String? newName,
    String? newBio,
    String? newCoverUrl,
  });
}

class ArtistUpdateRequestFirebaseServiceImpl
    implements ArtistUpdateRequestFirebaseService {
  final _db = FirebaseFirestore.instance;

  @override
  Future<Either> submitArtistUpdateRequest({
    required String artistId,
    String? newName,
    String? newBio,
    String? newCoverUrl,
  }) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return const Left('Not signed in');

      // payload: chỉ set field nào có thay đổi
      final Map<String, dynamic> payload = {
        'artistId': artistId,
        'userId': uid,
        'status': 'pending',
        'rejectReason': null,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (newName != null) payload['newName'] = newName;
      if (newBio != null) payload['newBio'] = newBio;
      if (newCoverUrl != null) payload['newCoverUrl'] = newCoverUrl;

      // Upsert: nếu đã có request pending của artist này → update, không tạo spam
      final q = await _db
          .collection('artistUpdateRequests')
          .where('artistId', isEqualTo: artistId)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();

      if (q.docs.isNotEmpty) {
        await q.docs.first.reference.update(payload);
      } else {
        payload['createdAt'] = FieldValue.serverTimestamp();
        await _db.collection('artistUpdateRequests').add(payload);
      }

      return const Right(true);
    } catch (e) {
      return Left(e.toString());
    }
  }
}
