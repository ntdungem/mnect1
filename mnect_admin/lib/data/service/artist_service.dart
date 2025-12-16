import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect_admin/data/models/artist_model.dart';

class ArtistService {
  final FirebaseFirestore _firestore;

  ArtistService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _artistsCol =>
      _firestore.collection('artists');

  /// stream toàn bộ artists (sau này có thể filter theo status)
  Stream<List<ArtistModel>> streamArtists() {
    return _artistsCol.orderBy('name').snapshots().map(
        (snap) => snap.docs.map((d) => ArtistModel.fromFirestore(d)).toList());
  }

  /// cập nhật status (approved / pending / rejected ...)
  Future<void> updateStatus({
    required String artistId,
    required String status,
  }) async {
    await _artistsCol.doc(artistId).update({
      'status': status,
    });
  }
}
