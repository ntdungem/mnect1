import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/album_request_upload_model.dart';
class AlbumUpdateRequestService {
  final FirebaseFirestore _firestore;

  AlbumUpdateRequestService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _reqCol =>
      _firestore.collection('albumUpdateRequests');

  CollectionReference<Map<String, dynamic>> get _albumsCol =>
      _firestore.collection('albums');

  CollectionReference<Map<String, dynamic>> get _songsCol =>
      _firestore.collection('songs');

  // ✅ Không orderBy để khỏi bị “missing createdAt” + khỏi cần composite index
  Stream<List<AlbumUpdateRequestModel>> streamPending() {
    return _reqCol
        .where('status', isEqualTo: 'pending')
        .snapshots()
        .map((snap) {
      final list =
          snap.docs.map(AlbumUpdateRequestModel.fromFirestore).toList();
      list.sort((a, b) {
        final ad = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bd = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bd.compareTo(ad);
      });
      return list;
    });
  }

  String _slug(String input) {
    final s = input
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[\s_]+'), '-')
        .replaceAll(RegExp(r'[^a-z0-9\-]'), '')
        .replaceAll(RegExp(r'-+'), '-');
    return s.isEmpty ? 'item' : s;
  }

  Future<void> approve({
    required AlbumUpdateRequestModel request,
    required String adminUid,
  }) async {
    final reqRef = _reqCol.doc(request.id);

    await _firestore.runTransaction((txn) async {
      final reqSnap = await txn.get(reqRef);
      if (!reqSnap.exists) throw Exception('Request not found: ${request.id}');
      final d = reqSnap.data() ?? <String, dynamic>{};

      final action = (d['action'] ?? request.action).toString();

      if (action == 'create') {
        final artistId = (d['artistId'] ?? request.artistId).toString();
        final title = (d['title'] ?? request.title ?? '').toString();
        final coverUrl = (d['coverUrl'] ?? request.coverUrl ?? '').toString();
        final releaseTs = d['releaseDate'];
        final releaseDate = releaseTs is Timestamp ? releaseTs.toDate() : null;

        final rawTracks = (d['tracks'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AlbumTrackRequestModel.fromMap)
            .toList();

        if (artistId.isEmpty || title.isEmpty || coverUrl.isEmpty) {
          throw Exception(
              'Invalid album create request (missing artistId/title/coverUrl)');
        }
        if (rawTracks.isEmpty) {
          throw Exception('Invalid album create request (tracks is empty)');
        }
        for (final t in rawTracks) {
          if (t.title.trim().isEmpty || t.audioUrl.trim().isEmpty) {
            throw Exception('Invalid track (missing title/audioUrl)');
          }
        }

        // albumId “đẹp” theo slug (giống dataset bạn đang dùng)
        final suggestedAlbumId = '${artistId}-${_slug(title)}';
        final albumRef = _albumsCol.doc(suggestedAlbumId);

        final existed = await txn.get(albumRef);
        final finalAlbumRef = existed.exists ? _albumsCol.doc() : albumRef;
        final albumId = finalAlbumRef.id;

        final List<String> songIds = [];

        // tạo song docs trước để lấy songIds
        for (var i = 0; i < rawTracks.length; i++) {
          final t = rawTracks[i];
          final songId = '${_slug(t.title)}-$albumId';
          final songRef = _songsCol.doc(songId);

          final trackArtists = (t.artistIds ?? [])
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();

          final effectiveArtists =
              trackArtists.isNotEmpty ? trackArtists : <String>[artistId];

          // imageUrl có thể rỗng => app fallback dùng coverUrl album
          txn.set(songRef, {
            'title': t.title,
            // 'artists': <String>[artistId],
            'artists': effectiveArtists,
            'albumId': albumId,
            'type': 'album-track',
            'audioUrl': t.audioUrl,
            'imageUrl':
                (t.imageUrl == null || t.imageUrl!.isEmpty) ? '' : t.imageUrl,
            'duration': t.duration,
            'price': t.price ?? '6500',
            'teaserStart': t.teaserStart,
            'teaserDuration': t.teaserDuration,
            'releaseDate':
                releaseDate != null ? Timestamp.fromDate(releaseDate) : null,
            'streamCount': 0,
            'status': 'published',
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
            'approvedBy': adminUid,
          });

          songIds.add(songId);
        }

        final albumArtists = <String>{artistId};
        for (final t in request.tracks) {
          for (final a in (t.artistIds ?? [])) {
            final s = a.toString().trim();
            if (s.isNotEmpty) albumArtists.add(s);
          }
        }

        // tạo album doc
        txn.set(finalAlbumRef, {
          'title': title,
          // 'artists': <String>[artistId],
          'artists': request.albumArtistIds.toList(),
          'coverUrl': coverUrl,
          'releaseDate':
              releaseDate != null ? Timestamp.fromDate(releaseDate) : null,
          'songIds': songIds,
          'status': 'published',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
          'approvedBy': adminUid,
        });

        // update request
        txn.update(reqRef, {
          'status': 'published',
          'rejectReason': null,
          'approvedAlbumId': albumId,
          'approvedSongIds': songIds,
          'approvedAt': FieldValue.serverTimestamp(),
          'approvedBy': adminUid,
        });
      } else if (action == 'delete') {
        final targetAlbumId =
            (d['targetAlbumId'] ?? request.targetAlbumId ?? '').toString();
        if (targetAlbumId.isEmpty) {
          throw Exception('Invalid delete request (missing targetAlbumId)');
        }

        final albumRef = _albumsCol.doc(targetAlbumId);
        final albumSnap = await txn.get(albumRef);

        if (albumSnap.exists) {
          final albumData = albumSnap.data() ?? <String, dynamic>{};
          final songIds = (albumData['songIds'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList();

          // soft delete album
          txn.update(albumRef, {
            'status': 'deleted',
            'deletedAt': FieldValue.serverTimestamp(),
            'deletedBy': adminUid,
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // soft delete songs thuộc album
          for (final sid in songIds) {
            if (sid.trim().isEmpty) continue;
            txn.update(_songsCol.doc(sid), {
              'status': 'deleted',
              'deletedAt': FieldValue.serverTimestamp(),
              'deletedBy': adminUid,
              'updatedAt': FieldValue.serverTimestamp(),
            });
          }
        }

        txn.update(reqRef, {
          'status': 'approved',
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
    required AlbumUpdateRequestModel request,
    required String adminUid,
    String? reason,
  }) async {
    await _reqCol.doc(request.id).update({
      'status': 'rejected',
      'rejectReason': reason,
      'rejectedAt': FieldValue.serverTimestamp(),
      'rejectedBy': adminUid,
    });
  }
}
