import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/domain/entities/artist/artist.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/search/search.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/domain/repository/search/search.dart';

class SearchRepositoryImpl implements SearchRepository {
  final FirebaseFirestore _firestore;

  SearchRepositoryImpl(this._firestore);

  @override
  Future<SearchResultEntity> searchAll(String rawQuery) async {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) {
      return SearchResultEntity.empty;
    }
    try{
    // chạy song song cho nhanh
    final futures = await Future.wait([
      _firestore.collection('artists').get(),
      _firestore.collection('albums').get(),
      _firestore.collection('songs').get(),
      _firestore
          .collection('playlists')
          .where('isPublic', isEqualTo: true)
          .get(),
    ]);
    

    final artistsSnap = futures[0] as QuerySnapshot<Map<String, dynamic>>;
    final albumsSnap = futures[1] as QuerySnapshot<Map<String, dynamic>>;
    final songsSnap = futures[2] as QuerySnapshot<Map<String, dynamic>>;
    final playlistsSnap = futures[3] as QuerySnapshot<Map<String, dynamic>>;

    final Map<String, String?> albumCoverMap = {
        for (final doc in albumsSnap.docs)
          doc.id: (doc.data()['coverUrl'] as String?)
      };

    final Map<String, String> artistNameMap = {};
      for (final doc in artistsSnap.docs) {
        final data = doc.data();
        final name = (data['name'] as String? ?? '').trim();
        if (name.isNotEmpty) {
          artistNameMap[doc.id] = name;
        }
      }

    // ARTISTS
    final artists = artistsSnap.docs.where((doc) {
        final data = doc.data();
        final name = (data['name'] as String? ?? '').toLowerCase();
        return name.contains(query);
      }).map((doc) {
        final data = doc.data();
        return ArtistEntity(
          id: doc.id,
          name: data['name'] ?? '',
          avatarUrl: data['avatarUrl'],
          bio: data['bio'],
          coversUrl: data['coversUrl'],
          followers: (data['followers'] as num?)?.toInt(),
          ownerUserId: data['ownerUserId'],
          status: data['status'],
        );
      }).toList();


    // ALBUMS
    final albums = albumsSnap.docs.where((doc) {
      final title = (doc.data()['title'] as String? ?? '').toLowerCase();
      return title.contains(query);
    }).map((doc) {
      final data = doc.data();
      return AlbumEntity(
        id: doc.id,
        title: data['title'] ?? '',
        coverUrl: data['coverUrl'],
        artistIds: (data['artists'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
        // artistNames có thể được fill ở chỗ khác, hoặc bạn join nếu đã cache
        artistNames: null,
        releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
      );
    }).toList();

    // SONGS (single + album-track)
    final songs = songsSnap.docs.where((doc) {
      final title = (doc.data()['title'] as String? ?? '').toLowerCase();
      return title.contains(query);
    }).map((doc) {
      final data = doc.data();
      final String? albumId = data['albumId'] as String?;
      final String rawImage = (data['imageUrl'] as String? ?? '').trim();

        // Nếu không có imageUrl (album-track) thì lấy cover từ album
        String? albumCoverUrl;
        if (rawImage.isEmpty && albumId != null) {
          albumCoverUrl = albumCoverMap[albumId];
        }
        final List<String>? artistIds = (data['artists'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList();
        final List<String>? artistNames = artistIds
            ?.map((id) => artistNameMap[id])
            .whereType<String>()
            .toList();
      return SongEntity(
        id: doc.id,
        title: data['title'] ?? '',
        artistIds: (data['artists'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList(),
        artistNames: artistNames,
        albumId: data['albumId'],
        type: data['type'],
        audioUrl: data['audioUrl'],
        imageUrl: rawImage.isNotEmpty? rawImage:null,
        duration: data['duration'],
        releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
        albumCoverUrl: albumCoverUrl,
      );
    }).toList();

    // PLAYLISTS (chỉ playlist public: system + user public)
    final playlists = playlistsSnap.docs.where((doc) {
      final title = (doc.data()['title'] as String? ?? '').toLowerCase();
      return title.contains(query);
    }).map((doc) {
      final data = doc.data();
      return PlaylistEntity(
        id: doc.id,
        title: data['title'] ?? '',
        coverUrl: data['coverUrl'],
        ownerId: data['ownerId'],
        isSystem: data['isSystem'] ?? false,
      );
    }).toList();

    return SearchResultEntity(
      artists: artists,
      albums: albums,
      songs: songs,
      playlists: playlists,
    );
    }catch (e, st){
      debugPrint('SearchRepositoryImpl.searchAll error: $e\n$st');
      rethrow; // cho Cubit biết là có lỗi
    }
  }
}
