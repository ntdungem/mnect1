import 'package:cloud_firestore/cloud_firestore.dart';

class SongModel {
  final String id;
  final String title;
  final String? albumId;
  final List<String> artistIds;
  final String? imageUrl;
  final String? audioUrl;
  final int duration; // giây
  final String type; // single | album-track
  final String status; // draft | pending | published | rejected
  final int price; // giá
  final int teaserStart; // giây
  final int teaserDuration; // giây
  final DateTime? releaseDate;

  SongModel({
    required this.id,
    required this.title,
    this.albumId,
    required this.artistIds,
    this.imageUrl,
    this.audioUrl,
    required this.duration,
    required this.type,
    required this.status,
    required this.price,
    required this.teaserStart,
    required this.teaserDuration,
    this.releaseDate,
  });

  factory SongModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return SongModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      albumId: data['albumId'] as String?,
      artistIds: (data['artists'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      imageUrl: data['imageUrl'] as String?,
      audioUrl: data['audioUrl'] as String?,
      duration: (data['duration'] as num?)?.toInt() ?? 0,
      type: data['type'] as String? ?? 'album-track',
      status: data['status'] as String? ?? 'published',
      price: (data['price'] as num?)?.toInt() ?? 0,
      teaserStart: (data['teaserStart'] as num?)?.toInt() ?? 0,
      teaserDuration: (data['teaserDuration'] as num?)?.toInt() ?? 30,
      releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'albumId': albumId,
      'artists': artistIds,
      'imageUrl': imageUrl,
      'audioUrl': audioUrl,
      'duration': duration,
      'type': type,
      'status': status,
      'price': price,
      'teaserStart': teaserStart,
      'teaserDuration': teaserDuration,
      if (releaseDate != null) 'releaseDate': Timestamp.fromDate(releaseDate!),
    };
  }
}
