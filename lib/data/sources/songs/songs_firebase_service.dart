import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:dartz/dartz_unsafe.dart';
// import 'package:mnect/data/models/songs/songs.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/service_locator.dart';

abstract class SongsFirebaseService {
  Future<Either> getNewSongs();
  Future<Either> AddOrRemoveFavoriteSongs();
  Future<Either> getArtistTopSongs(String artistId);

}

class SongsFirebaseServiceImpl extends SongsFirebaseService {
  @override
  Future<Either> getNewSongs() async {
    try {
      var data = await FirebaseFirestore.instance
          .collection('songs')
          .where('type', isEqualTo: 'single')
          .where('status', isEqualTo: 'published')
          .orderBy('releaseDate', descending: true)
          .limit(10)
          .get();

      final List<SongEntity> rawSongs = data.docs.map((doc) {
        final data = doc.data();

        final artistIds = (data['artists'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];

        return SongEntity(
          id: doc.id,
          title: data['title'] ?? '',
          artistIds: artistIds,
          artistNames: const [], // tạm thời rỗng, lát nữa fill
          albumId: data['albumId'],
          type: data['type'],
          audioUrl: data['audioUrl'],
          imageUrl: data['imageUrl'],
          duration: (data['duration'] as num?)?.toInt(),
          releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
          teaserStart: (data['teaserStart'] as num?)?.toInt(),
          teaserDuration: (data['teaserDuration'] as num?)?.toInt(),
          price: (data['price'] as num?)?.toInt(),
          status: data['status'] ?? '',
          streamCount: (data['streamCount'] as num?)?.toInt(),
        );
      }).toList();

      if (rawSongs.isEmpty) {
        return Right(<SongEntity>[]);
      }

      // 3. Gom tất cả artistId xuất hiện trong danh sách songs
      final Set<String> artistIdSet = {};
      for (final song in rawSongs) {
        if (song.artistIds != null) {
          artistIdSet.addAll(song.artistIds!);
        }
      }

      // Nếu không có artistId nào -> trả luôn danh sách raw
      if (artistIdSet.isEmpty) {
        return Right(rawSongs);
      }

      // 4. Dùng whereIn để lấy thông tin nghệ sĩ theo từng nhóm 10 id
      final Map<String, String> artistNameById = {};
      final idsList = artistIdSet.toList();

      for (var i = 0; i < idsList.length; i += 10) {
        final chunk = idsList.sublist(
          i,
          min(i + 10, idsList.length),
        );

        final artistSnap = await FirebaseFirestore.instance
            .collection('artists')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();

        for (final doc in artistSnap.docs) {
          final data = doc.data();
          artistNameById[doc.id] = data['name'] ?? '';
        }
      }

      // 5. Gắn artistNames cho từng bài hát
      final List<SongEntity> songs = rawSongs.map((song) {
        final ids = song.artistIds ?? [];
        final names = ids
            .map((id) => artistNameById[id])
            .whereType<String>() // bỏ null
            .toList();

        return SongEntity(
          id: song.id,
          title: song.title,
          artistIds: song.artistIds,
          artistNames: names,
          albumId: song.albumId,
          type: song.type,
          audioUrl: song.audioUrl,
          imageUrl: song.imageUrl,
          duration: song.duration,
          releaseDate: song.releaseDate,
          price: song.price,
          status: song.status,
          teaserStart: song.teaserStart,
          teaserDuration: song.teaserDuration,
        );
      }).toList();

      return Right(songs);
    } catch (e) {
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> AddOrRemoveFavoriteSongs() {
    // TODO: implement AddOrRemoveFavoriteSongs
    throw UnimplementedError();
  }
  
  @override
  Future<Either> getArtistTopSongs(String artistId) async {
    try {
      // 1. Lấy 5 bài có streamCount cao nhất của nghệ sĩ này
      final snapshot = await FirebaseFirestore.instance
          .collection('songs')
          .where('artists', arrayContains: artistId)
          .where('status', isEqualTo: 'published')
          .orderBy('streamCount', descending: true)
          // .limit(5)
          .get();

      // 2. Map sang rawSongs giống getNewSongs
      final List<SongEntity> rawSongs = snapshot.docs.map((doc) {
        final data = doc.data();

        final artistIds = (data['artists'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];

        return SongEntity(
          id: doc.id,
          title: data['title'] ?? '',
          artistIds: artistIds,
          artistNames: const [], // tạm thời rỗng, lát nữa fill
          albumId: data['albumId'],
          type: data['type'],
          audioUrl: data['audioUrl'],
          imageUrl:
              data['imageUrl'], // có thì dùng, không có sẽ fallback từ album
          duration: (data['duration'] as num?)?.toInt(),
          releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
          teaserStart: (data['teaserStart'] as num?)?.toInt(),
          teaserDuration: (data['teaserDuration'] as num?)?.toInt(),
          price: (data['price'] as num?)?.toInt(),
          status: data['status'] ?? '',
          streamCount: (data['streamCount'] as num?)?.toInt() ?? 0,
        );
      }).toList();

      if (rawSongs.isEmpty) {
        return Right(<SongEntity>[]);
      }

      // 3. Gom tất cả artistId xuất hiện trong danh sách songs
      final Set<String> artistIdSet = {};
      for (final song in rawSongs) {
        if (song.artistIds != null) {
          artistIdSet.addAll(song.artistIds!);
        }
      }

      // Nếu không có artistId nào -> trả luôn danh sách raw
      // (nhưng vẫn sẽ join album cover ở bước dưới)
      // => không return Right(rawSongs) ở đây nữa

      // 4. Join sang collection artists để lấy tên nghệ sĩ
      final Map<String, String> artistNameById = {};
      final idsList = artistIdSet.toList();

      for (var i = 0; i < idsList.length; i += 10) {
        final chunk = idsList.sublist(
          i,
          min(i + 10, idsList.length),
        );

        final artistSnap = await FirebaseFirestore.instance
            .collection('artists')
            .where(FieldPath.documentId, whereIn: chunk)
            .get();

        for (final doc in artistSnap.docs) {
          final data = doc.data();
          artistNameById[doc.id] = data['name'] ?? '';
        }
      }

      // 5. Gom albumId cho các bài type = album-track để lấy cover từ albums
      final Set<String> albumIdSet = {};
      for (final song in rawSongs) {
        if (song.type == 'album-track' &&
            song.albumId != null &&
            song.albumId!.isNotEmpty) {
          albumIdSet.add(song.albumId!);
        }
      }

      final Map<String, String> albumCoverById = {};
      if (albumIdSet.isNotEmpty) {
        final albumIdsList = albumIdSet.toList();

        for (var i = 0; i < albumIdsList.length; i += 10) {
          final chunk = albumIdsList.sublist(
            i,
            min(i + 10, albumIdsList.length),
          );

          final albumSnap = await FirebaseFirestore.instance
              .collection('albums')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();

          for (final doc in albumSnap.docs) {
            final data = doc.data();
            // tuỳ cấu trúc collection albums của bạn:
            // ưu tiên coverUrl, fallback imageUrl
            final cover = (data['coverUrl'] as String?) ??
                (data['imageUrl'] as String?) ??
                '';
            albumCoverById[doc.id] = cover;
          }
        }
      }

      // 6. Gắn artistNames + imageUrl (fallback từ album cover nếu là album-track)
      final List<SongEntity> songs = rawSongs.map((song) {
        final ids = song.artistIds ?? [];
        final names =
            ids.map((id) => artistNameById[id]).whereType<String>().toList();

        // nếu bài chưa có imageUrl và là album-track thì lấy từ albums
        String? resolvedImageUrl = song.imageUrl;
        if ((resolvedImageUrl == null || resolvedImageUrl.isEmpty) &&
            song.type == 'album-track' &&
            song.albumId != null) {
          resolvedImageUrl = albumCoverById[song.albumId!];
        }

        return SongEntity(
          id: song.id,
          title: song.title,
          artistIds: song.artistIds,
          artistNames: names,
          albumId: song.albumId,
          type: song.type,
          audioUrl: song.audioUrl,
          imageUrl: resolvedImageUrl,
          duration: song.duration,
          releaseDate: song.releaseDate,
          price: song.price,
          status: song.status,
          teaserStart: song.teaserStart,
          teaserDuration: song.teaserDuration,
          streamCount: song.streamCount ?? 0,
        );
      }).toList();

      return Right(songs);
    } catch (e) {
      return const Left('An error occurred, please try again!');
    }
  }

}
