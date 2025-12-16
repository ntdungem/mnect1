// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:flutter/foundation.dart';
// import 'package:mnect/domain/entities/song/song.dart';
// import 'package:mnect/domain/repository/radio_queue/radio_queue.dart';

// class RadioQueueRepositoryImpl implements RadioQueueRepository {
//   final FirebaseFirestore _firestore;

//   RadioQueueRepositoryImpl(this._firestore);

//   @override
//   Future<List<SongEntity>> buildRadioQueue(
//     SongEntity seed, {
//     int limit = 30,
//   }) async {
//     // bảo vệ limit
//     final int safeLimit = limit <= 0 ? 30 : limit;

//     final List<SongEntity> result = [];
//     final Set<String> seenIds = {};

//     // 1️⃣ add seed lên đầu queue
//     result.add(seed);
//     seenIds.add(seed.id);

//     try {
//       // 2️⃣ lấy bài cùng album (nếu có albumId)
//       if (seed.albumId != null && seed.albumId!.isNotEmpty) {
//         final sameAlbumSnap = await _firestore
//             .collection('songs')
//             .where('albumId', isEqualTo: seed.albumId)
//             // .orderBy('trackNumber', descending: false)
//             .limit(safeLimit) // tạm thời, sau này có thể chia nhỏ hơn
//             .get();

//         for (final doc in sameAlbumSnap.docs) {
//           if (doc.id == seed.id) continue; // bỏ chính nó
//           if (seenIds.contains(doc.id)) continue;

//           final song = _mapSongDoc(doc);
//           result.add(song);
//           seenIds.add(song.id);

//           if (result.length >= safeLimit) {
//             return result;
//           }
//         }
//       }

//       // 3️⃣ bài cùng nghệ sĩ (arrayContainsAny artistIds)
//       final artistIds = seed.artistIds ?? [];
//       if (artistIds.isNotEmpty && result.length < safeLimit) {
//         final sameArtistSnap = await _firestore
//             .collection('songs')
//             .where('artists', arrayContainsAny: artistIds)
//             .orderBy('releaseDate', descending: true)
//             .limit(safeLimit)
//             .get();

//         for (final doc in sameArtistSnap.docs) {
//           if (doc.id == seed.id) continue;
//           if (seenIds.contains(doc.id)) continue;

//           final song = _mapSongDoc(doc);
//           result.add(song);
//           seenIds.add(song.id);

//           if (result.length >= safeLimit) {
//             return result;
//           }
//         }
//       }

//       // 4️⃣ bổ sung bài mới / đề xuất chung (fallback)
//       if (result.length < safeLimit) {
//         final remaining = safeLimit - result.length;
//         final moreSnap = await _firestore
//             .collection('songs')
//             .orderBy('releaseDate', descending: true)
//             .limit(remaining * 2) // lấy dư để bỏ trùng
//             .get();

//         for (final doc in moreSnap.docs) {
//           if (seenIds.contains(doc.id)) continue;

//           final song = _mapSongDoc(doc);
//           result.add(song);
//           seenIds.add(song.id);

//           if (result.length >= safeLimit) break;
//         }
//       }

//       return result;
//     } catch (e, st) {
//       debugPrint('RadioQueueRepositoryImpl.buildRadioQueue error: $e\n$st');
//       rethrow;
//     }
//   }

//   // 🔧 map doc Firestore -> SongEntity
//   SongEntity _mapSongDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
//     final data = doc.data();

//     final String? albumId = data['albumId'] as String?;
//     final String rawImage = (data['imageUrl'] as String? ?? '').trim();

//     // chú ý: nếu bạn có logic albumCoverMap giống SearchRepositoryImpl
//     // thì có thể inject map đó vào đây; ở ví dụ này mình chỉ map basic.
//     return SongEntity(
//       id: doc.id,
//       title: data['title'] ?? '',
//       artistIds: (data['artists'] as List<dynamic>?)
//           ?.map((e) => e.toString())
//           .toList(),
//       artistNames: null, // nếu muốn, có thể join từ artists ở tầng cao hơn
//       albumId: albumId,
//       type: data['type'],
//       audioUrl: data['audioUrl'],
//       imageUrl: rawImage.isNotEmpty ? rawImage : null,
//       duration: (data['duration'] as num?)?.toInt(),
//       releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
//       albumCoverUrl: null,
//     );
//   }
// }
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/domain/repository/radio_queue/radio_queue.dart';

class RadioQueueRepositoryImpl implements RadioQueueRepository {
  final FirebaseFirestore _firestore;

  RadioQueueRepositoryImpl(this._firestore);

  @override
  Future<List<SongEntity>> buildRadioQueue(
    SongEntity seed, {
    int limit = 30,
  }) async {
    final int safeLimit = limit <= 0 ? 30 : limit;

    final List<SongEntity> result = [];
    final Set<String> seenIds = {};

    try {
      // 1️⃣ Lấy toàn bộ artists + albums để join giống SearchRepositoryImpl
      final metaFutures = await Future.wait([
        _firestore.collection('artists').get(),
        _firestore.collection('albums').get(),
      ]);

      final artistsSnap = metaFutures[0] as QuerySnapshot<Map<String, dynamic>>;
      final albumsSnap = metaFutures[1] as QuerySnapshot<Map<String, dynamic>>;

      // Map artistId -> name
      final Map<String, String> artistNameMap = {};
      for (final doc in artistsSnap.docs) {
        final data = doc.data();
        final name = (data['name'] as String? ?? '').trim();
        if (name.isNotEmpty) {
          artistNameMap[doc.id] = name;
        }
      }

      // Map albumId -> coverUrl
      final Map<String, String?> albumCoverMap = {
        for (final doc in albumsSnap.docs)
          doc.id: (doc.data()['coverUrl'] as String?)
      };

      // 2️⃣ Thêm seed lên đầu queue (giữ nguyên, vì seed từ playlist/album/search
      //     đã có artistNames + albumCoverUrl được fill ở các luồng khác)
      result.add(seed);
      seenIds.add(seed.id);

      // 3️⃣ Bài cùng album
      if (seed.albumId != null && seed.albumId!.isNotEmpty) {
        final sameAlbumSnap = await _firestore
            .collection('songs')
            .where('albumId', isEqualTo: seed.albumId)
            // .orderBy('trackNumber', descending: false)
            .limit(safeLimit)
            .get();

        for (final doc in sameAlbumSnap.docs) {
          if (doc.id == seed.id) continue;
          if (seenIds.contains(doc.id)) continue;

          final song = _mapSongDoc(
            doc,
            artistNameMap: artistNameMap,
            albumCoverMap: albumCoverMap,
          );
          result.add(song);
          seenIds.add(song.id);

          if (result.length >= safeLimit) {
            return result;
          }
        }
      }

      // 4️⃣ Bài cùng nghệ sĩ (dựa trên mảng artistIds)
      final artistIds = seed.artistIds ?? [];
      if (artistIds.isNotEmpty && result.length < safeLimit) {
        final sameArtistSnap = await _firestore
            .collection('songs')
            .where('artists', arrayContainsAny: artistIds)
            .orderBy('releaseDate', descending: true)
            .limit(safeLimit)
            .get();

        for (final doc in sameArtistSnap.docs) {
          if (doc.id == seed.id) continue;
          if (seenIds.contains(doc.id)) continue;

          final song = _mapSongDoc(
            doc,
            artistNameMap: artistNameMap,
            albumCoverMap: albumCoverMap,
          );
          result.add(song);
          seenIds.add(song.id);

          if (result.length >= safeLimit) {
            return result;
          }
        }
      }

      // 5️⃣ Fallback: bài mới phát hành chung (đề xuất thêm)
      if (result.length < safeLimit) {
        final remaining = safeLimit - result.length;
        final moreSnap = await _firestore
            .collection('songs')
            .orderBy('releaseDate', descending: true)
            .limit(remaining * 2)
            .get();

        for (final doc in moreSnap.docs) {
          if (seenIds.contains(doc.id)) continue;

          final song = _mapSongDoc(
            doc,
            artistNameMap: artistNameMap,
            albumCoverMap: albumCoverMap,
          );
          result.add(song);
          seenIds.add(song.id);

          if (result.length >= safeLimit) break;
        }
      }

      return result;
    } catch (e, st) {
      debugPrint('RadioQueueRepositoryImpl.buildRadioQueue error: $e\n$st');
      rethrow;
    }
  }

  /// Map 1 document song -> SongEntity, JOIN sẵn artistNames + albumCoverUrl
  SongEntity _mapSongDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    required Map<String, String> artistNameMap,
    required Map<String, String?> albumCoverMap,
  }) {
    final data = doc.data();

    final String? albumId = data['albumId'] as String?;
    final String rawImage = (data['imageUrl'] as String? ?? '').trim();

    final List<String>? artistIds =
        (data['artists'] as List<dynamic>?)?.map((e) => e.toString()).toList();

    // join artistNames giống SearchRepositoryImpl
    final List<String>? artistNames =
        artistIds?.map((id) => artistNameMap[id]).whereType<String>().toList();

    // nếu không có imageUrl riêng (album-track) thì lấy cover từ album
    String? albumCoverUrl;
    if (rawImage.isEmpty && albumId != null) {
      albumCoverUrl = albumCoverMap[albumId];
    }

    return SongEntity(
      id: doc.id,
      title: data['title'] ?? '',
      artistIds: artistIds,
      artistNames: artistNames,
      albumId: albumId,
      type: data['type'],
      audioUrl: data['audioUrl'],
      imageUrl: rawImage.isNotEmpty ? rawImage : null,
      duration: (data['duration'] as num?)?.toInt(),
      releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
      albumCoverUrl: albumCoverUrl,
    );
  }
}
