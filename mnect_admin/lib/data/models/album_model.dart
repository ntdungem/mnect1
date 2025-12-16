import 'package:cloud_firestore/cloud_firestore.dart';

class AlbumModel {
  final String id;
  final String title;
  final String? coverUrl;

  /// list id artist (ví dụ ["blackpink"])
  final List<String> artistIds;

  /// list id bài hát
  final List<String> songIds;

  final DateTime? releaseDate;

  /// draft | pending | published | rejected (đặt default published cho data cũ)
  final String status;

  // /// uid artist user tạo album (nếu có)
  // final String? createdBy;

  // final DateTime? createdAt;
  // final DateTime? updatedAt;

  AlbumModel({
    required this.id,
    required this.title,
    this.coverUrl,
    required this.artistIds,
    required this.songIds,
    this.releaseDate,
    required this.status,
    // this.createdBy,
    // this.createdAt,
    // this.updatedAt,
  });

  factory AlbumModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};

    return AlbumModel(
      id: doc.id,
      title: data['title'] as String? ?? '',
      coverUrl: data['coverUrl'] as String?,
      artistIds: (data['artists'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      songIds: (data['songIds'] as List<dynamic>? ?? [])
          .map((e) => e as String)
          .toList(),
      releaseDate: (data['releaseDate'] as Timestamp?)?.toDate(),
      status: data['status'] as String? ?? 'published',
      // createdBy: data['createdBy'] as String?,
      // createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      // updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'coverUrl': coverUrl,
      'artists': artistIds,
      'songIds': songIds,
      'releaseDate':
          releaseDate != null ? Timestamp.fromDate(releaseDate!) : null,
      'status': status,
    //   'createdBy': createdBy,
    //   if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    //   if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }
}
