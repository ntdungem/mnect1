import 'dart:io';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

class SongUpdateRequestFirebaseService {
  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  SongUpdateRequestFirebaseService({
    FirebaseFirestore? firestore,
    FirebaseStorage? storage,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _storage = storage ?? FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> get _reqCol =>
      _firestore.collection('songUpdateRequests');

  /// ✅ CREATE request: upload audio + cover vào đúng folder Storage hiện tại
  /// - audio:  songs/requests/<artistId>/<requestId>.<ext>
  /// - cover:  covers/requests/<artistId>/<requestId>.<ext>
  Future<String> createSongRequest({
    required String artistId,
    required String title,
    required PlatformFile audioFile,
    PlatformFile? coverFile,
    int? price,
  }) async {
    final reqRef = _reqCol.doc();
    final requestId = reqRef.id;

    // upload audio
    final audioUrl = await _uploadPlatformFile(
      file: audioFile,
      path: 'songs/requests/$artistId/$requestId${_ext(audioFile.name)}',
      contentType: _guessAudioContentType(audioFile.name),
    );

    // upload cover (optional)
    String? coverUrl;
    if (coverFile != null) {
      coverUrl = await _uploadPlatformFile(
        file: coverFile,
        path: 'covers/requests/$artistId/$requestId${_ext(coverFile.name)}',
        contentType: _guessImageContentType(coverFile.name),
      );
    }

    await reqRef.set({
      'artistId': artistId,
      'action': 'create',
      'newTitle': title,
      'newAudioUrl': audioUrl,
      'newCoverUrl': coverUrl,
      'price': price,
      'status': 'pending',
      'rejectReason': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return requestId;
  }

  /// ✅ DELETE request: chỉ tạo request, admin duyệt rồi mới xoá thật
  Future<String> requestDeleteSong({
    required String artistId,
    required String songId,
  }) async {
    final reqRef = _reqCol.doc();

    await reqRef.set({
      'artistId': artistId,
      'action': 'delete',
      'songId': songId,
      'status': 'pending',
      'rejectReason': null,
      'createdAt': FieldValue.serverTimestamp(),
    });

    return reqRef.id;
  }

  // ----------------- helpers -----------------

  String _ext(String name) {
    final i = name.lastIndexOf('.');
    if (i < 0) return '';
    return name.substring(i); // includes dot
  }

  String _guessAudioContentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.mp3')) return 'audio/mpeg';
    if (lower.endsWith('.m4a')) return 'audio/mp4';
    if (lower.endsWith('.wav')) return 'audio/wav';
    return 'application/octet-stream';
  }

  String _guessImageContentType(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'application/octet-stream';
  }

  Future<String> _uploadPlatformFile({
    required PlatformFile file,
    required String path,
    required String contentType,
  }) async {
    final ref = _storage.ref().child(path);

    UploadTask task;

    // Web: thường có bytes
    if (kIsWeb) {
      final Uint8List? bytes = file.bytes;
      if (bytes == null) {
        throw Exception(
            'Web upload requires bytes. Please pick file with bytes.');
      }
      task = ref.putData(bytes, SettableMetadata(contentType: contentType));
    } else {
      // Mobile/Desktop: có path
      if (file.path == null) {
        throw Exception('File path is null.');
      }
      task = ref.putFile(
        // ignore: avoid_dynamic_calls
        File(file.path!),
        SettableMetadata(contentType: contentType),
      );
    }

    final snap = await task;
    return await snap.ref.getDownloadURL();
  }
}
