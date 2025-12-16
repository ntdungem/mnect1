import 'package:cloud_firestore/cloud_firestore.dart';

class SongMiniModel {
  final String id;
  final String title;
  final int duration; // giây
  final String status;

  SongMiniModel({
    required this.id,
    required this.title,
    required this.duration,
    required this.status,
  });

  factory SongMiniModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return SongMiniModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      duration: (data['duration'] as num?)?.toInt() ?? 0,
      status: data['status'] as String? ?? 'published',
    );
  }
}
