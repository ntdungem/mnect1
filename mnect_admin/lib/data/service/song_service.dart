import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/song_model.dart';

class SongService {
  final FirebaseFirestore _firestore;

  SongService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _songsCol =>
      _firestore.collection('songs');

  /// Stream toàn bộ songs (sau này có thể thêm filter theo status, artist, album)
  Stream<List<SongModel>> streamSongs() {
    return _songsCol.orderBy('title').snapshots().map(
          (snap) => snap.docs.map((d) => SongModel.fromFirestore(d)).toList(),
        );
  }

  /// Đổi status bài hát: published / pending / rejected / draft ...
  Future<void> updateStatus({
    required String songId,
    required String status,
  }) async {
    await _songsCol.doc(songId).update({
      'status': status,
      // 'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
