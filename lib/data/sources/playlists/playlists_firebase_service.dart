import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:mnect/data/models/playlists/playlist.dart';
import 'package:mnect/data/models/songs/song.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';

abstract class PlaylistsFirebaseService {
  Future<Either> getUserPlaylists();
  Future<Either> getCuratedPlaylists();
  Future<Either> getPlaylistSongs(String playlistId);
  Stream<Either> watchUserPlaylists();

  /// NEW: bảo đảm tồn tại My Favorites cho current user, Right<String> = playlistId
  Future<Either> ensureMyFavoritesPlaylist();

  /// NEW: tạo playlist cá nhân
  Future<Either> createUserPlaylist(String title, {String? coverUrl});

  /// NEW: thêm bài hát vào playlist
  Future<Either> addSongToPlaylist(String playlistId, String songId);

  /// NEW: toggle 1 bài trong My Favorites, Right<bool> = có nằm trong My Fav sau khi toggle
  Future<Either> toggleSongInMyFavorites(String songId);
  Future<Either> isSongInMyFavorites(String songId);

  Future<Either> updatePlaylistTitle(String playlistId, String newTitle);
  Future<Either> updatePlaylistCoverUrl(String playlistId, String coverUrl);
  Future<Either> removeSongFromPlaylist(String playlistId, String songId);
  Future<Either> deletePlaylist(String playlistId);
  Future<Either> refreshTodayTopHitIfNeeded({int limit = 30});

}

extension on PlaylistsFirebaseServiceImpl {
  Future<Either<String, Map<String, dynamic>>> _getPlaylistDataForOwner(
    String playlistId,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return const Left('User not logged in');

    final ref =
        FirebaseFirestore.instance.collection('playlists').doc(playlistId);
    final snap = await ref.get();
    if (!snap.exists) return const Left('Playlist not found');

    final data = snap.data() ?? {};
    final ownerId = (data['ownerId'] ?? '').toString();
    if (ownerId != user.uid)
      return const Left('You are not the owner of this playlist');

    return Right(data);
  }
}

class PlaylistsFirebaseServiceImpl extends PlaylistsFirebaseService {
  
  List<PlaylistEntity> _mapUserPlaylistsQuery(
    QuerySnapshot<Map<String, dynamic>> query,
  ) {
    return query.docs.map((doc) {
      final data = doc.data();

      return PlaylistEntity(
        id: doc.id,
        title: data['title'] ?? '',
        coverUrl: data['coverUrl'],
        ownerId: data['ownerId'],
        isSystem: data['isSystem'] ?? true,
        status: data['status'],
        songIds: (data['songIds'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
    }).toList();
  }

  String _dateKeyLocal() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  
  @override
  Future<Either> getUserPlaylists() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const Left('User not logged in');
      }

      final query = await FirebaseFirestore.instance
          .collection('playlists')
          .where('ownerId', isEqualTo: user.uid)
          // .orderBy('createdAt',
          //     descending: true) // nếu chưa có createdAt thì tạm xoá dòng này
          .limit(20)
          .get();

      final playlists = _mapUserPlaylistsQuery(query);

      // List<PlaylistEntity> playlists = [];

      // var data = await FirebaseFirestore.instance
      //     .collection('playlists')
      //     .where('ownerId', isEqualTo: user.uid)
      //     .limit(20)
      //     .get();

      // for (var doc in data.docs) {
      //   final model = PlaylistModel.fromFirestore(
      //       doc as DocumentSnapshot<Map<String, dynamic>>);
      //   playlists.add(model.toEntity());
      // }

      return Right(playlists);
    } catch (e) {
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Stream<Either> watchUserPlaylists() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      // trả về stream 1 phần tử lỗi luôn
      return Stream.value(const Left('User not logged in'));
    }

    final firestore = FirebaseFirestore.instance;

    return firestore
        .collection('playlists')
        .where('ownerId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map<Either>((query) {
      try {
        final playlists = _mapUserPlaylistsQuery(query);
        return Right(playlists);
      } catch (e, st) {
        debugPrint('watchUserPlaylists map error: $e\n$st');
        return const Left('An error occurred, please try again!');
      }
    });
  }

  @override
  Future<Either> getCuratedPlaylists() async {
    try {
      List<PlaylistEntity> playlists = [];

      final query = await FirebaseFirestore.instance
          .collection('playlists')
          .where('ownerId', isNull: true)
          .where('isPublic', isEqualTo: true)
          .get();

      // for (var doc in query.docs) {
      //   final data = doc.data();
      final List<PlaylistEntity> sys_playlists = query.docs.map((doc) {
        final data = doc.data();

        return PlaylistEntity(
          id: doc.id,
          title: data['title'] ?? '',
          coverUrl: data['coverUrl'],
          ownerId: data['ownerId'], // sẽ là null
          isSystem: data['isSystem'] ?? false,
          songIds: (data['songIds'] as List<dynamic>? ?? [])
              .map((e) => e.toString())
              .toList(),
        );
      }).toList();

      return Right(sys_playlists);
    } catch (e) {
      print('🔥 getCuratedPlaylists error: $e');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> getPlaylistSongs(String playlistId) async {
    try {
      final firestore = FirebaseFirestore.instance;

      // 1. Lấy doc playlist -> songIds
      final playlistDoc =
          await firestore.collection('playlists').doc(playlistId).get();

      if (!playlistDoc.exists) {
        return const Left('Playlist not found');
      }

      final data = playlistDoc.data() ?? {};
      final List<String> songIds = (data['songIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();

      if (songIds.isEmpty) {
        return const Right(<SongEntity>[]);
      }

      // 2. Lấy songs bằng whereIn (chia chunk 10 id / query)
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
            .get();

        songModels.addAll(
          snap.docs.map((doc) => SongModel.fromSnapshot(doc)),
        );
      }

      if (songModels.isEmpty) {
        // playlist có songIds nhưng không tìm thấy doc nào trong songs
        return const Right(<SongEntity>[]);
      }

      // 3. Lấy danh sách albumId cần cover (cho type = album-track)
      final List<String> albumIds = songModels
          .where((s) => s.type == 'album-track' && (s.albumId ?? '').isNotEmpty)
          .map((s) => s.albumId!)
          .toSet()
          .toList();

      final Map<String, String> albumCoverById = {};

      if (albumIds.isNotEmpty) {
        for (int i = 0; i < albumIds.length; i += chunkSize) {
          final chunk = albumIds.sublist(
            i,
            i + chunkSize > albumIds.length ? albumIds.length : i + chunkSize,
          );

          final albumSnap = await firestore
              .collection('albums')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();

          for (final doc in albumSnap.docs) {
            final aData = doc.data();
            // đổi 'coverUrl' theo đúng field trong albums của bạn
            albumCoverById[doc.id] = (aData['coverUrl'] ?? '').toString();
          }
        }
      }

      // 4. Join sang artists để lấy đầy đủ tên artist cho mỗi bài hát
      //    (artists trong songs đang là array artistIds)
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
            // thay 'name' = field hiển thị của bạn (name / displayName / artistName...)
            artistNameById[doc.id] = (aData['name'] ?? '').toString();
          }
        }
      }

      // 5. Map sang SongEntity + gán albumCoverUrl + danh sách artistNames
      final List<SongEntity> songs = songModels.map((m) {
        final coverFromAlbum = (m.type == 'album-track' &&
                m.albumId != null &&
                m.albumId!.isNotEmpty)
            ? (albumCoverById[m.albumId!] ?? '')
            : null;

        final artistNames = m.artistIds
            .map((id) =>
                artistNameById[id] ?? id) // fallback: nếu chưa có doc artist
            .toList();

        return m.toEntity(
          albumCoverUrl: coverFromAlbum,
          artistNames: artistNames,
        );
      }).toList();

      // 6. Sắp xếp lại theo thứ tự songIds trong playlist
      songs.sort((a, b) {
        final idxA = songIds.indexOf(a.id);
        final idxB = songIds.indexOf(b.id);
        return idxA.compareTo(idxB);
      });

      return Right(songs);
    } catch (e, st) {
      debugPrint('getPlaylistSongs error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  Future<String> _ensureMyFavoritesPlaylistId(String uid) async {
    final firestore = FirebaseFirestore.instance;

    final userRef = firestore.collection('users').doc(uid);
    final userSnap = await userRef.get();
    final userData = userSnap.data() ?? {};
    final myFavCoverUrl =
        'https://firebasestorage.googleapis.com/v0/b/mnect01.firebasestorage.app/o/covers%2Fplaylists%2Ffav_covers.jpg?alt=media';


    String? existingId = userData['myFavPlaylistId'] as String?;

    // 1. Nếu user đã có myFavPlaylistId -> kiểm tra doc playlist có tồn tại không
    if (existingId != null && existingId.isNotEmpty) {
      final existingRef = firestore.collection('playlists').doc(existingId);
      final existingSnap = await existingRef.get();
      if (existingSnap.exists) {
        // OK, dùng lại id cũ
        return existingId;
      }

      // Trường hợp "mồ côi": field có nhưng doc bị xóa.
      // Tạo lại playlist với CHÍNH id đó cho đồng bộ.
      await existingRef.set({
        'title': 'My Favorites',
        'ownerId': uid,
        'isPublic': false,
        'isSystem': true,
        'systemKey': 'my-fav',
        'songIds': <String>[],
        'coverUrl': myFavCoverUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return existingId;
    }

    // 2. User chưa có field -> tạo mới playlist + lưu vào user
    final String newId = 'my-fav-$uid';
    final newRef = firestore.collection('playlists').doc(newId);

    await newRef.set({
      'title': 'My Favorites',
      'ownerId': uid,
      'isPublic': false,
      'isSystem': true,
      'systemKey': 'my-fav',
      'songIds': <String>[],
      'coverUrl': myFavCoverUrl,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });

    await userRef.update({
      'myFavPlaylistId': newId,
    });

    return newId;
  }

  /// Public API: bảo đảm tồn tại playlist My Favorites cho current user.
  /// Right<String> = playlistId

  @override
  Future<Either> addSongToPlaylist(String playlistId, String songId) async {
    try {
      final firestore = FirebaseFirestore.instance;
      final playlistRef = firestore.collection('playlists').doc(playlistId);

      await playlistRef.update({
        'songIds': FieldValue.arrayUnion([songId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return const Right(null);
    } catch (e, st) {
      debugPrint('addSongToPlaylist error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> createUserPlaylist(String title, {String? coverUrl}) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const Left('User not logged in');
      }

      final firestore = FirebaseFirestore.instance;
      final docRef = firestore.collection('playlists').doc();

      final data = {
        'title': title,
        'ownerId': user.uid,
        'isPublic': false,
        'isSystem': false,
        'songIds': <String>[],
        'coverUrl': coverUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      await docRef.set(data);

      final entity = PlaylistEntity(
        id: docRef.id,
        title: title,
        coverUrl: coverUrl,
        ownerId: user.uid,
        isSystem: false,
      );

      return Right(entity);
    } catch (e, st) {
      debugPrint('createUserPlaylist error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> ensureMyFavoritesPlaylist() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const Left('User not logged in');
      }

      final playlistId = await _ensureMyFavoritesPlaylistId(user.uid);
      return Right(playlistId);
    } catch (e, st) {
      debugPrint('ensureMyFavoritesPlaylist error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> toggleSongInMyFavorites(String songId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const Left('User not logged in');
      }

      final firestore = FirebaseFirestore.instance;
      final playlistId = await _ensureMyFavoritesPlaylistId(user.uid);
      final playlistRef = firestore.collection('playlists').doc(playlistId);

      final snap = await playlistRef.get();
      final data = snap.data() ?? {};
      final List<String> songIds = (data['songIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();

      final bool isCurrentlyFav = songIds.contains(songId);

      await playlistRef.update({
        'songIds': isCurrentlyFav
            ? FieldValue.arrayRemove([songId])
            : FieldValue.arrayUnion([songId]),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return Right(!isCurrentlyFav);
    } catch (e, st) {
      debugPrint('toggleSongInMyFavorites error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> isSongInMyFavorites(String songId) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        return const Left('User not logged in');
      }

      final firestore = FirebaseFirestore.instance;

      // Đọc myFavPlaylistId từ users/{uid}
      final userSnap = await firestore.collection('users').doc(user.uid).get();
      final userData = userSnap.data() ?? {};
      final playlistId = userData['myFavPlaylistId'] as String?;

      if (playlistId == null || playlistId.isEmpty) {
        // chưa từng tạo My Favorites => chắc chắn chưa có bài
        return const Right(false);
      }

      final playlistSnap =
          await firestore.collection('playlists').doc(playlistId).get();
      final data = playlistSnap.data() ?? {};
      final List<String> songIds = (data['songIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList();

      final contains = songIds.contains(songId);
      return Right(contains);
    } catch (e, st) {
      debugPrint('isSongInMyFavorites error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> deletePlaylist(String playlistId) async {
    try {
      final either = await _getPlaylistDataForOwner(playlistId);
      return await either.fold((err) async => Left(err), (data) async {
        final isSystem = (data['isSystem'] as bool?) ?? false;
        if (isSystem) return const Left('System playlist cannot be deleted');

        await FirebaseFirestore.instance.collection('playlists').doc(playlistId).delete();
        return const Right(null);
      });
    } catch (e, st) {
      debugPrint('deletePlaylist error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> removeSongFromPlaylist(
      String playlistId, String songId) async {
    try {
      // ✅ cho phép remove nếu là owner (kể cả isSystem = true)
      final either = await _getPlaylistDataForOwner(playlistId);
      return await either.fold((err) async => Left(err), (_) async {
        await FirebaseFirestore.instance
            .collection('playlists')
            .doc(playlistId)
            .update({
          'songIds': FieldValue.arrayRemove([songId]),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return const Right(null);
      });
    } catch (e, st) {
      debugPrint('removeSongFromPlaylist error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> updatePlaylistCoverUrl(
      String playlistId, String coverUrl) async {
    try {
      final either = await _getPlaylistDataForOwner(playlistId);
      return await either.fold((err) async => Left(err), (data) async {
        final isSystem = (data['isSystem'] as bool?) ?? false;
        if (isSystem) return const Left('System playlist cannot change cover');

        await FirebaseFirestore.instance
            .collection('playlists')
            .doc(playlistId)
            .update({
          'coverUrl': coverUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return const Right(null);
      });
    } catch (e, st) {
      debugPrint('updatePlaylistCoverUrl error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }
  
  @override
  Future<Either> updatePlaylistTitle(String playlistId, String newTitle) async {
    try {
      final either = await _getPlaylistDataForOwner(playlistId);
      return await either.fold((err) async => Left(err), (data) async {
        final isSystem = (data['isSystem'] as bool?) ?? false;
        if (isSystem) return const Left('System playlist cannot be renamed');

        await FirebaseFirestore.instance
            .collection('playlists')
            .doc(playlistId)
            .update({
          'title': newTitle.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return const Right(null);
      });
    } catch (e, st) {
      debugPrint('updatePlaylistTitle error: $e\n$st');
      return const Left('An error occurred, please try again!');
    }
  }

  @override
  Future<Either> refreshTodayTopHitIfNeeded({int limit = 30}) async {
    try {
      final db = FirebaseFirestore.instance;
      const playlistId = 'tdth';
      final today = _dateKeyLocal();

      final playlistRef = db.collection('playlists').doc(playlistId);
      final playlistSnap = await playlistRef.get();
      final data = playlistSnap.data() ?? {};
      final existingDateKey = data['dateKey'] as String?;

      // cùng ngày -> khỏi update
      if (existingDateKey == today) {
        return const Right(null);
      }

      // top theo ngày
      final statsSnap = await db
          .collection('daily_song_stats')
          .doc(today)
          .collection('songs')
          .orderBy('count', descending: true)
          .limit(limit)
          .get();

      var topIds = statsSnap.docs.map((d) => d.id).toList();

      // fallback nếu hôm nay chưa có dữ liệu
      if (topIds.isEmpty) {
        final fallback = await db
            .collection('songs')
            .orderBy('streamCount', descending: true)
            .limit(limit)
            .get();
        topIds = fallback.docs.map((d) => d.id).toList();
      }

      await playlistRef.set({
        'songIds': topIds,
        'dateKey': today,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      return const Right(null);
    } catch (e) {
      return Left(e.toString());
    }
  }

}
