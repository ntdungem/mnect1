import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:path/path.dart' as p;

class SongRequestUpload {
  static final _storage = FirebaseStorage.instance;

  static Future<String> uploadAudio({
    required String requestId,
    required File file,
  }) async {
    final ext = p.extension(file.path); // .mp3 / .m4a ...
    final ref = _storage.ref('songs/requests/$requestId/audio$ext');
    final task =
        await ref.putFile(file, SettableMetadata(contentType: 'audio/*'));
    return task.ref.getDownloadURL();
  }

  static Future<String> uploadCover({
    required String requestId,
    required File file,
  }) async {
    final ext = p.extension(file.path); // .jpg/.png
    final ref = _storage.ref('covers/requests/$requestId/cover$ext');
    final task =
        await ref.putFile(file, SettableMetadata(contentType: 'image/*'));
    return task.ref.getDownloadURL();
  }
}
