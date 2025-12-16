// import 'dart:io';
// import 'dart:typed_data';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:file_picker/file_picker.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:firebase_storage/firebase_storage.dart';
// import 'package:flutter/foundation.dart' show kIsWeb;
// import 'package:just_audio/just_audio.dart';

// class AlbumTrackInput {
//   final String title;
//   final PlatformFile audioFile;

//   /// nếu bạn muốn cho user sửa tay thì truyền vào (optional),
//   /// còn không thì service sẽ tự đo bằng setUrl(audioUrl)
//   final int? durationOverrideSeconds;

//   const AlbumTrackInput({
//     required this.title,
//     required this.audioFile,
//     this.durationOverrideSeconds,
//   });
// }

// class AlbumUpdateRequestFirebaseService {
//   final FirebaseFirestore _firestore;
//   final FirebaseStorage _storage;
//   final FirebaseAuth _auth;

//   AlbumUpdateRequestFirebaseService({
//     FirebaseFirestore? firestore,
//     FirebaseStorage? storage,
//     FirebaseAuth? auth,
//   })  : _firestore = firestore ?? FirebaseFirestore.instance,
//         _storage = storage ?? FirebaseStorage.instance,
//         _auth = auth ?? FirebaseAuth.instance;

//   CollectionReference<Map<String, dynamic>> get _reqCol =>
//       _firestore.collection('albumUpdateRequests');

//   String _slug(String input) {
//     final s = input
//         .toLowerCase()
//         .trim()
//         .replaceAll(RegExp(r'[\s_]+'), '-')
//         .replaceAll(RegExp(r'[^a-z0-9\-]'), '')
//         .replaceAll(RegExp(r'-+'), '-');
//     return s.isEmpty ? 'item' : s;
//   }

//   String _guessImageContentType(String? ext) {
//     final e = (ext ?? '').toLowerCase();
//     if (e == 'png') return 'image/png';
//     if (e == 'webp') return 'image/webp';
//     return 'image/jpeg';
//   }

//   String _guessAudioContentType(String? ext) {
//     final e = (ext ?? '').toLowerCase();
//     if (e == 'wav') return 'audio/wav';
//     if (e == 'm4a') return 'audio/mp4';
//     return 'audio/mpeg'; // mp3
//   }

//   Future<String> _uploadPlatformFile({
//     required PlatformFile file,
//     required String path,
//     required String contentType,
//   }) async {
//     final ref = _storage.ref(path);
//     final meta = SettableMetadata(contentType: contentType);

//     // Web: bytes
//     if (kIsWeb) {
//       final Uint8List? bytes = file.bytes;
//       if (bytes == null) {
//         throw Exception('Web upload requires withData:true to get bytes.');
//       }
//       await ref.putData(bytes, meta);
//       return ref.getDownloadURL();
//     }

//     // Mobile/Desktop: path or bytes
//     if (file.path != null) {
//       await ref.putFile(File(file.path!), meta);
//       return ref.getDownloadURL();
//     }

//     final bytes = file.bytes;
//     if (bytes == null) throw Exception('File has no path/bytes');
//     await ref.putData(bytes, meta);
//     return ref.getDownloadURL();
//   }

//   Future<int> _probeDurationFromUrl(String url) async {
//     final player = AudioPlayer();
//     try {
//       final d = await player.setUrl(url);
//       return (d?.inSeconds ?? 0);
//     } finally {
//       await player.dispose();
//     }
//   }

//   /// Create album request: chỉ cần title + cover + list tracks (title + audio).
//   /// Các field album khác auto.
//   Future<void> createAlbumRequest({
//     required String artistId,
//     required String albumTitle,
//     required PlatformFile coverFile,
//     required List<AlbumTrackInput> tracks,
//     DateTime? releaseDate, // optional, mặc định now
//   }) async {
//     final user = _auth.currentUser;
//     if (user == null) throw Exception('Not signed in');

//     final title = albumTitle.trim();
//     if (title.isEmpty) throw Exception('Album title is empty');
//     if (tracks.isEmpty) throw Exception('Please add at least 1 track');

//     final now = DateTime.now().millisecondsSinceEpoch;
//     final albumSlug = _slug(title);

//     // 1) upload cover -> /covers/
//     final coverExt = coverFile.extension ?? 'jpg';
//     final coverUrl = await _uploadPlatformFile(
//       file: coverFile,
//       path: 'covers/albums/$artistId/${albumSlug}_$now.$coverExt',
//       contentType: _guessImageContentType(coverExt),
//     );

//     // 2) upload tracks audio -> /songs/
//     final List<Map<String, dynamic>> trackMaps = [];
//     for (final t in tracks) {
//       final trackTitle = t.title.trim();
//       if (trackTitle.isEmpty) throw Exception('A track title is empty');

//       final audioExt = t.audioFile.extension ?? 'mp3';
//       final trackSlug = _slug(trackTitle);

//       final audioUrl = await _uploadPlatformFile(
//         file: t.audioFile,
//         path: 'songs/$artistId/albums/$albumSlug/${trackSlug}_$now.$audioExt',
//         contentType: _guessAudioContentType(audioExt),
//       );

//       final duration =
//           (t.durationOverrideSeconds != null && t.durationOverrideSeconds! > 0)
//               ? t.durationOverrideSeconds!
//               : await _probeDurationFromUrl(audioUrl);

//       trackMaps.add({
//         'title': trackTitle,
//         'audioUrl': audioUrl,
//         'imageUrl': '', // ✅ album-track có thể dùng chung cover album
//         'duration': duration,
//         // bạn có thể bổ sung các field này sau nếu cần
//         'price': 0,
//         'teaserStart': 0,
//         'teaserDuration': 30,
//       });
//     }

//     // 3) tạo request doc
//     await _reqCol.add({
//       'action': 'create',
//       'status': 'pending',
//       'artistId': artistId,
//       'requesterUserId': user.uid,
//       'createdAt': FieldValue.serverTimestamp(),
//       'title': title,
//       'coverUrl': coverUrl,
//       'releaseDate': Timestamp.fromDate(releaseDate ?? DateTime.now()),
//       'tracks': trackMaps,
//       'rejectReason': null,
//       'approvedAlbumId': '',
//       'approvedSongIds': <String>[],
//     });
//   }

//   Future<void> requestDeleteAlbum({
//     required String artistId,
//     required String targetAlbumId,
//   }) async {
//     final user = _auth.currentUser;
//     if (user == null) throw Exception('Not signed in');

//     final id = targetAlbumId.trim();
//     if (id.isEmpty) throw Exception('targetAlbumId is empty');

//     await _reqCol.add({
//       'action': 'delete',
//       'status': 'pending',
//       'artistId': artistId,
//       'requesterUserId': user.uid,
//       'createdAt': FieldValue.serverTimestamp(),
//       'rejectReason': null,
//       'targetAlbumId': id,
//     });
//   }
// }
import 'dart:io';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:just_audio/just_audio.dart';

class AlbumTrackInput {
  final String title;
  final PlatformFile audioFile;

  /// ✅ NEW: nhiều nghệ sĩ cho 1 track (id)
  final List<String> artistIds;

  /// optional business fields
  final int? price;
  final int? teaserStart;
  final int? teaserDuration;

  /// nếu bạn muốn cho user sửa tay thì truyền vào (optional),
  /// còn không thì service sẽ tự đo bằng setUrl(audioUrl)
  final int? durationOverrideSeconds;

  const AlbumTrackInput({
    required this.title,
    required this.audioFile,
    required this.artistIds,
    this.price,
    this.teaserStart,
    this.teaserDuration,
    this.durationOverrideSeconds,
  });
}

class AlbumUpdateRequestFirebaseService {
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;
  final FirebaseAuth _auth;

  AlbumUpdateRequestFirebaseService({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance,
        _auth = auth ?? FirebaseAuth.instance;

  CollectionReference<Map<String, dynamic>> get _reqCol =>
      _firestore.collection('albumUpdateRequests');

  String _slug(String input) {
    final s = input
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[\s_]+'), '-')
        .replaceAll(RegExp(r'[^a-z0-9\-]'), '')
        .replaceAll(RegExp(r'-+'), '-');
    return s.isEmpty ? 'item' : s;
  }

  String _guessImageContentType(String? ext) {
    final e = (ext ?? '').toLowerCase();
    if (e == 'png') return 'image/png';
    if (e == 'webp') return 'image/webp';
    return 'image/jpeg';
  }

  String _guessAudioContentType(String? ext) {
    final e = (ext ?? '').toLowerCase();
    if (e == 'wav') return 'audio/wav';
    if (e == 'm4a') return 'audio/mp4';
    return 'audio/mpeg'; // mp3
  }

  Future<String> _uploadPlatformFile({
    required PlatformFile file,
    required String path,
    required String contentType,
  }) async {
    final ref = _storage.ref().child(path);

    if (kIsWeb) {
      final bytes = file.bytes;
      if (bytes == null) {
        throw Exception(
            'Web file has no bytes. Ensure pickFiles(withData: true).');
      }
      await ref.putData(
        bytes,
        SettableMetadata(contentType: contentType),
      );
    } else {
      final fp = file.path;
      if (fp == null) throw Exception('File path is null');
      await ref.putFile(
        File(fp),
        SettableMetadata(contentType: contentType),
      );
    }

    return await ref.getDownloadURL();
  }

  Future<int> _measureDurationSeconds(String audioUrl) async {
    final player = AudioPlayer();
    try {
      await player.setUrl(audioUrl);
      final d = player.duration;
      if (d == null) return 0;
      return d.inSeconds;
    } catch (_) {
      return 0;
    } finally {
      await player.dispose();
    }
  }

  /// ✅ CREATE album request (pending)
  ///
  /// - artistId: owner/primary artist (bắt buộc)
  /// - albumArtistIds: artists cho album (optional). Nếu null => mặc định [artistId]
  /// - tracks: mỗi track bắt buộc có artistIds (nhiều nghệ sĩ)
  Future<String> createAlbumRequest({
    required String artistId,
    required String title,
    required PlatformFile coverFile,
    required List<AlbumTrackInput> tracks,
    List<String>? albumArtistIds,
    DateTime? releaseDate,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');

    if (title.trim().isEmpty) throw Exception('Album title is required');
    if (tracks.isEmpty) throw Exception('Album must have at least 1 track');

    // album artists: luôn phải có primary artistId
    final albumArtists = <String>{
      artistId,
      ...((albumArtistIds ?? const <String>[])
          .where((e) => e.trim().isNotEmpty)),
    }.toList();

    // tạo request doc trước để lấy id
    final reqRef = _reqCol.doc();
    final reqId = reqRef.id;

    // upload cover
    final coverExt = (coverFile.extension ?? 'jpg').toLowerCase();
    final coverPath =
        'covers/album_requests/$artistId/${reqId}_${_slug(title)}.$coverExt';

    final coverUrl = await _uploadPlatformFile(
      file: coverFile,
      path: coverPath,
      contentType: _guessImageContentType(coverExt),
    );

    // upload tracks audio + build track maps
    final List<Map<String, dynamic>> trackMaps = [];
    final slugAlbum = _slug(title);

    for (int i = 0; i < tracks.length; i++) {
      final t = tracks[i];
      final trackTitle = t.title.trim();
      if (trackTitle.isEmpty) {
        throw Exception('Track #${i + 1} title is required');
      }

      // track artists: luôn phải có primary artistId
      final trackArtists = <String>{
        artistId,
        ...t.artistIds.where((e) => e.trim().isNotEmpty),
      }.toList();

      final audioExt = (t.audioFile.extension ?? 'mp3').toLowerCase();
      final audioPath =
          'songs/album_requests/$artistId/$reqId/${(i + 1).toString().padLeft(2, '0')}_${_slug(trackTitle)}.$audioExt';

      final audioUrl = await _uploadPlatformFile(
        file: t.audioFile,
        path: audioPath,
        contentType: _guessAudioContentType(audioExt),
      );

      final duration =
          t.durationOverrideSeconds ?? await _measureDurationSeconds(audioUrl);

      trackMaps.add({
        'title': trackTitle,
        'audioUrl': audioUrl,
        'duration': duration,
        // ✅ KEY CHUẨN: artists
        'artists': trackArtists,
        // album-track: imageUrl có thể rỗng để dùng chung cover album
        'imageUrl': '',
        'price': (t.price ?? 0),
        'teaserStart': (t.teaserStart ?? 0),
        'teaserDuration': (t.teaserDuration ?? 30),
      });
    }

    await reqRef.set({
      'action': 'create',
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
      'requesterUserId': user.uid,

      // primary owner
      'artistId': artistId,

      // ✅ NEW: album artists list
      'artists': albumArtists,

      'title': title.trim(),
      'coverUrl': coverUrl,
      'releaseDate':
          releaseDate != null ? Timestamp.fromDate(releaseDate) : null,

      // tracks
      'tracks': trackMaps,

      // admin output fields
      'approvedAlbumId': '',
      'approvedSongIds': <String>[],
      'approvedAt': null,
      'approvedBy': null,
      'rejectReason': null,
      'rejectedAt': null,
      'rejectedBy': null,
    });

    return reqId;
  }
  Future<void> requestDeleteAlbum({
    required String artistId,
    required String targetAlbumId,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');

    final id = targetAlbumId.trim();
    if (id.isEmpty) throw Exception('targetAlbumId is empty');

    await _reqCol.add({
      'action': 'delete',
      'status': 'pending',
      'artistId': artistId,
      'requesterUserId': user.uid,
      'createdAt': FieldValue.serverTimestamp(),
      'rejectReason': null,
      'targetAlbumId': id,
    });
  }
}
