import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect/domain/entities/song/song.dart';

class SongModel {
  final String id;
  final String title;
  final String audioUrl;
  final int duration;
  final String? imageUrl;
  final String? albumId;
  final DateTime releaseDate;
  final String type;
  final List<String> artistIds;
  final int? price;
  final String? status;

  SongModel({
    required this.id,
    required this.title,
    required this.audioUrl,
    required this.duration,
    required this.releaseDate,
    required this.type,
    required this.artistIds,
    this.imageUrl,
    this.albumId,
    this.price,
    this.status,
  });

  factory SongModel.fromSnapshot(DocumentSnapshot snap) {
    final data = snap.data() as Map<String, dynamic>;

    return SongModel(
      id: snap.id,
      title: data['title'] ?? '',
      audioUrl: data['audioUrl'] ?? '',
      duration: data['duration'] ?? 0,
      imageUrl: data['imageUrl'],
      albumId: data['albumId'],
      releaseDate: (data['releaseDate'] as Timestamp).toDate(),
      type: data['type'] ?? 'single',
      artistIds: (data['artists'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      price: data['price'] ?? 0,
      status: data['status'] ?? '',
    );
  }

  SongEntity toEntity({
    String? albumCoverUrl,
    List<String>? artistNames,
  }) {
    return SongEntity(
      id: id,
      title: title,
      audioUrl: audioUrl,
      duration: duration,
      imageUrl: imageUrl,
      albumId: albumId,
      releaseDate: releaseDate,
      type: type,
      artistIds: artistIds,
      albumCoverUrl: albumCoverUrl,
      artistNames: artistNames ?? const [],
      price: price,
      status: status,
    );
  }
}
