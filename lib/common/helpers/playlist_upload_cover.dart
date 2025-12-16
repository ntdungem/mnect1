import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

Future<String> uploadPlaylistCover({
  required String playlistId,
  required File file,
}) async {
  final ref = FirebaseStorage.instance
      .ref()
      .child('covers')
      .child('playlists')
      .child('$playlistId.jpg');

  await ref.putFile(file);
  return ref.getDownloadURL();
}
