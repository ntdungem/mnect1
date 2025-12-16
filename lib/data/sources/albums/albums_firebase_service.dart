import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:flutter/widgets.dart';
import 'package:mnect/data/models/songs/song.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/domain/entities/song/song.dart';

abstract class AlbumsFirebaseService {
  Future<Either> getNewsAlbums();
  Future<Either> getAlbumSongs(String albumId);
  Future<Either> getArtistAlbums(String artistId, {int limit = 3});
  Stream<Either> watchNewsAlbums();

}

class AlbumsFirebaseServiceImpl extends AlbumsFirebaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Helper: build AlbumEntity list + gán artistNames
  Future<List<AlbumEntity>> _buildAlbumsWithArtists(
    QuerySnapshot<Map<String, dynamic>> query) async {
    final List<AlbumEntity> rawAlbums = query.docs.map((doc) {
      final data = doc.data();

      final artistIds = (data['artists'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      return AlbumEntity(
        id: doc.id,
        title: data['title'] ?? '',
        coverUrl: data['coverUrl'],
        artistIds: artistIds,
        artistNames: const [],
        releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
        status: data['status'] as String?,
      );
    }).toList();

    if (rawAlbums.isEmpty) return <AlbumEntity>[];

    // Gom tất cả artistId từ albums
    final Set<String> artistIdSet = {};
    for (final album in rawAlbums) {
      if (album.artistIds != null) {
        artistIdSet.addAll(album.artistIds!);
      }
    }

    if (artistIdSet.isEmpty) return rawAlbums;

    // Fetch artists theo từng nhóm 10 id (giới hạn whereIn)
    final Map<String, String> artistNameById = {};
    final idsList = artistIdSet.toList();

    for (var i = 0; i < idsList.length; i += 10) {
      final chunk = idsList.sublist(
        i,
        min(i + 10, idsList.length),
      );

      final artistSnap = await _firestore
          .collection('artists')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();

      for (final doc in artistSnap.docs) {
        final data = doc.data();
        artistNameById[doc.id] = data['name'] ?? '';
      }
    }

    // Gắn artistNames cho từng album
    final List<AlbumEntity> albums = rawAlbums.map((album) {
      final ids = album.artistIds ?? [];
      final names =
          ids.map((id) => artistNameById[id]).whereType<String>().toList();

      return AlbumEntity(
        id: album.id,
        title: album.title,
        coverUrl: album.coverUrl,
        artistIds: album.artistIds,
        artistNames: names,
        releaseDate: album.releaseDate,
        status: album.status,
      );
    }).toList();

    return albums;
  }

  @override
  Future<Either> getNewsAlbums() async {
    try {
      final query = await FirebaseFirestore.instance
          .collection('albums')
          .where('status', isEqualTo: 'published')
          .orderBy('releaseDate', descending: true)
          .limit(20)
          .get();

      final List<AlbumEntity> rawAlbums = query.docs.map((doc) {
        final data = doc.data();

        final artistIds = (data['artists'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [];

        return AlbumEntity(
          id: doc.id,
          title: data['title'] ?? '',
          coverUrl: data['coverUrl'],
          artistIds: artistIds,
          artistNames: const [],
          releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
        );
      }).toList();

      if (rawAlbums.isEmpty) {
        return Right(<AlbumEntity>[]);
      }

      // 3. Gom tất cả artistId từ albums
      final Set<String> artistIdSet = {};
      for (final album in rawAlbums) {
        if (album.artistIds != null) {
          artistIdSet.addAll(album.artistIds!);
        }
      }

      // Nếu không có artistId nào -> return luôn
      if (artistIdSet.isEmpty) {
        return Right(rawAlbums);
      }

      // 4. Fetch artists theo từng nhóm 10 id (giới hạn whereIn)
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

      // 5. Gắn artistNames cho từng album
      final List<AlbumEntity> albums = rawAlbums.map((album) {
        final ids = album.artistIds ?? [];
        final names = ids
            .map((id) => artistNameById[id])
            .whereType<String>() // bỏ null
            .toList();

        return AlbumEntity(
          id: album.id,
          title: album.title,
          coverUrl: album.coverUrl,
          artistIds: album.artistIds,
          artistNames: names,
          releaseDate: album.releaseDate,
        );
      }).toList();

      return Right(albums);
    } catch (e) {
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> getAlbumSongs(String albumId) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // 1. Lấy album để đọc songIds + cover
      final albumDoc = await firestore.collection('albums').doc(albumId).get();

      if (!albumDoc.exists) {
        return const Left('Album not found');
      }

      final albumData = albumDoc.data() ?? {};
      final List<String> songIds =
          (albumData['songIds'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList();

      // coverUrl chung của album (dùng cho album-track)
      final String albumCoverUrl = (albumData['coverUrl'] ?? '').toString();

      if (songIds.isEmpty) {
        return const Right(<SongEntity>[]);
      }

      // 2. Lấy songs theo songIds (chia chunk 10 vì giới hạn whereIn)
      const int chunkSize = 10;
      final List<SongModel> songModels = [];

      for (int i = 0; i < songIds.length; i += chunkSize) {
        final chunk = songIds.sublist(
          i,
          i + chunkSize > songIds.length ? songIds.length : i + chunkSize,
        );

        final snap = await firestore
            .collection('songs')
            .where(FieldPath.documentId, whereIn: chunk)
            .where('status', isEqualTo: 'published')
            // nếu muốn chắc chắn chỉ lấy track thuộc album:
            // .where('type', isEqualTo: 'album-track')
            .get();

        songModels.addAll(
          snap.docs.map((doc) => SongModel.fromSnapshot(doc)),
        );
      }

      if (songModels.isEmpty) {
        return const Right(<SongEntity>[]);
      }

      // 3. Join artists để hiển thị đầy đủ tên nghệ sĩ cho từng bài
      final Set<String> artistIdSet = {};
      for (final s in songModels) {
        artistIdSet.addAll(s.artistIds); // đảm bảo SongModel có field này
      }
      final List<String> artistIds = artistIdSet.toList();

      final Map<String, String> artistNameById = {};

      if (artistIds.isNotEmpty) {
        for (int i = 0; i < artistIds.length; i += chunkSize) {
          final chunk = artistIds.sublist(
            i,
            i + chunkSize > artistIds.length ? artistIds.length : i + chunkSize,
          );

          final artistSnap = await firestore
              .collection('artists')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();

          for (final doc in artistSnap.docs) {
            final aData = doc.data();
            // field tên nghệ sĩ của bạn (name / displayName / artistName...)
            artistNameById[doc.id] = (aData['name'] ?? '').toString();
          }
        }
      }

      // 4. Map sang SongEntity, gán albumCoverUrl & artistNames cho mỗi bài
      final List<SongEntity> songs = songModels.map((m) {
        final artistNames = m.artistIds
            .map((id) => artistNameById[id] ?? id) // fallback id nếu thiếu doc
            .toList();

        return m.toEntity(
          albumCoverUrl: albumCoverUrl,
          artistNames: artistNames,
        );
      }).toList();

      // 5. Sắp xếp lại đúng thứ tự songIds trong album
      songs.sort((a, b) {
        final idxA = songIds.indexOf(a.id);
        final idxB = songIds.indexOf(b.id);
        return idxA.compareTo(idxB);
      });

      return Right(songs);
    } catch (e, st) {
      debugPrint('getAlbumSongs error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> getArtistAlbums(String artistId, {int limit = 3}) async {
    try {
      final query = await _firestore
          .collection('albums')
          .where('status', isEqualTo: 'published')
          .where('artists', arrayContains: artistId)
          .orderBy('releaseDate', descending: true)
          .limit(limit)
          .get();

      final albums = await _buildAlbumsWithArtists(query);
      return Right(albums);
    } catch (e) {
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Stream<Either> watchNewsAlbums() {
    final queryStream = _firestore
        .collection('albums')
        .where('status', isEqualTo: 'published')
        .orderBy('releaseDate', descending: true)
        .limit(20)
        .snapshots();

    // Mỗi lần snapshot thay đổi -> build lại danh sách AlbumEntity
    return queryStream.asyncMap((query) async {
      try {
        // dùng helper đã có để join artistNames
        final albums = await _buildAlbumsWithArtists(query);
        return Right(albums);
      } catch (e, st) {
        debugPrint('watchNewsAlbums error: $e\n$st');
        return const Left('An error occurred, please try again!');
      }
    });
  }


  // @override
  // Future<Either> getAlbumSongs(String albumId) async {
  //   try {
  //     final firestore = FirebaseFirestore.instance;

  //     final snap = await firestore
  //         .collection('songs')
  //         .where('albumId', isEqualTo: albumId)
  //         .where('type', isEqualTo: 'album-track') // đúng với schema bạn gửi
  //         .get();

  //     final songs = snap.docs
  //         .map((doc) => SongModel.fromSnapshot(doc).toEntity())
  //         .toList();

  //     return Right(songs);
  //   } catch (e) {
  //     print('getAlbumSongs error: $e');
  //     return const Left('An error occurred, please try again!');
  //   }
  // }
}
