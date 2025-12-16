import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/artist_update_request.dart'; // nếu bạn đang dùng chung file khác thì bỏ dòng này
import 'package:mnect_admin/data/models/song_request_upload.dart';

class SongUpdateRequestService {
  final FirebaseFirestore _firestore;

  SongUpdateRequestService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _requestsCol =>
      _firestore.collection('songUpdateRequests');

  CollectionReference<Map<String, dynamic>> get _songsCol =>
      _firestore.collection('songs');

  Stream<List<SongUpdateRequestModel>> streamPending() {
    return _requestsCol
        .where('status', isEqualTo: 'pending')
        // .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((d) => SongUpdateRequestModel.fromFirestore(d))
            .toList());
  }

  Future<void> approve({
    required SongUpdateRequestModel request,
    required String adminUid,
  }) async {
    final requestRef = _requestsCol.doc(request.id);

    await _firestore.runTransaction((txn) async {
      final reqSnap = await txn.get(requestRef);
      if (!reqSnap.exists) {
        throw Exception('Request not found: ${request.id}');
      }

      final reqData = reqSnap.data() ?? <String, dynamic>{};
      // final action =
      //     (reqData['action'] ?? reqData['type'] ?? request.action).toString();
      final action = (reqData['action'] ?? request.action).toString();

      if (action == 'create') {
        final title = (reqData['title'] ?? request.title ?? '').toString();
        final artistId = (reqData['artistId'] ?? request.artistId).toString();
        final audioUrl =
            (reqData['audioUrl'] ?? request.audioUrl ?? '').toString();

        if (title.isEmpty || artistId.isEmpty || audioUrl.isEmpty) {
          throw Exception(
              'Invalid create request (missing title/artistId/audioUrl)');
        }

        final newSongRef = _songsCol.doc(); // auto id

        final imageUrl =
            (reqData['imageUrl'] ?? request.imageUrl ?? '').toString();
        final albumId =
            (reqData['albumId'] ?? request.albumId ?? '').toString();
        final songType =
            (reqData['type'] ?? request.songType ?? 'single').toString();

        final duration =
            (reqData['duration'] as num?)?.toInt() ?? request.duration ?? 0;
        final price = (reqData['price'] as num?)?.toInt() ?? request.price ?? 0;

        final teaserStart = (reqData['teaserStart'] as num?)?.toInt() ??
            request.teaserStart ??
            0;
        final teaserDuration = (reqData['teaserDuration'] as num?)?.toInt() ??
            request.teaserDuration ??
            30;

        final releasedDateTs = reqData['releasedDate'];
        DateTime? releasedDate;
        if (releasedDateTs is Timestamp) releasedDate = releasedDateTs.toDate();

        txn.set(newSongRef, {
          'title': title,
          // songs của bạn đang join bằng artists ids => set array artists
          'artists': <String>[artistId],
          'albumId': albumId.isEmpty ? null : albumId,
          'type': songType,
          'audioUrl': audioUrl,
          'imageUrl': imageUrl.isEmpty ? null : imageUrl,
          'duration': duration,
          'price': price,
          'teaserStart': teaserStart,
          'teaserDuration': teaserDuration,
          'releaseDate':
              releasedDate != null ? Timestamp.fromDate(releasedDate) : null,
          'streamCount': 0,
          'status': 'published',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'approvedBy': adminUid,
        });

        txn.update(requestRef, {
          'status': 'published',
          'rejectReason': null,
          'approvedSongId': newSongRef.id,
          'approvedAt': FieldValue.serverTimestamp(),
          'approvedBy': adminUid,
        });
      } else if (action == 'delete') {
        final targetSongId =
            (reqData['songId'] ?? request.targetSongId ?? '').toString();
        if (targetSongId.isEmpty) {
          throw Exception('Invalid delete request (missing targetSongId)');
        }

        final songRef = _songsCol.doc(targetSongId);
        final songSnap = await txn.get(songRef);

        if (songSnap.exists) {
          // ✅ soft delete an toàn hơn
          txn.update(songRef, {
            'status': 'deleted',
            'deletedAt': FieldValue.serverTimestamp(),
            'deletedBy': adminUid,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        txn.update(requestRef, {
          'status': 'published',
          'rejectReason': null,
          'approvedAt': FieldValue.serverTimestamp(),
          'approvedBy': adminUid,
        });
      } else {
        throw Exception('Unknown action: $action');
      }
    });
  }

  Future<void> reject({
    required SongUpdateRequestModel request,
    required String adminUid,
    String? reason,
  }) async {
    await _requestsCol.doc(request.id).update({
      'status': 'rejected',
      'rejectReason': reason,
      'rejectedAt': FieldValue.serverTimestamp(),
      'rejectedBy': adminUid,
    });
  }
}
