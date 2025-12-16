import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/album_model.dart';
import 'package:mnect_admin/data/models/song_mini_model.dart';

class AlbumService {
  final FirebaseFirestore _firestore;

  AlbumService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _albumsCol =>
      _firestore.collection('albums');

  /// Stream toàn bộ album (sau này có thể filter theo status)
  Stream<List<AlbumModel>> streamAlbums() {
    return _albumsCol.orderBy('title').snapshots().map(
          (snap) => snap.docs.map((d) => AlbumModel.fromFirestore(d)).toList(),
        );
  }

  Future<void> updateStatus({
    required String albumId,
    required String status,
  }) async {
    await _albumsCol.doc(albumId).update({
      'status': status,
      // 'updatedAt': FieldValue.serverTimestamp(),
    });
  }

    /// Lấy danh sách bài hát thuộc 1 album (dựa vào field albumId trong songs)
  Future<List<SongMiniModel>> fetchSongsOfAlbum(String albumId) async {
    final snap = await _firestore
        .collection('songs')
        .where('albumId', isEqualTo: albumId)
        .orderBy('title') // hoặc orderBy('releaseDate') tuỳ bạn
        .get();

    return snap.docs.map((d) => SongMiniModel.fromFirestore(d)).toList();
  }

}
