import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';

Future<String> uploadArtistCover({
  required String artistId,
  required File file,
}) async {
  final ref = FirebaseStorage.instance.ref().child(
        'artists/$artistId/covers/cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );

  await ref.putFile(
    file,
    SettableMetadata(contentType: 'image/jpeg'),
  );

  return await ref.getDownloadURL();
}
