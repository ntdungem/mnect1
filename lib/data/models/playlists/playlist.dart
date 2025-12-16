import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';

class PlaylistModel {
  String id;
  String? title;
  String? coverUrl;
  String? ownerId;
  bool? isSystem;
  String? status;

  PlaylistModel({
    required this.id,
    required this.title,
    required this.coverUrl,
    required this.ownerId,
    required this.isSystem,
    this.status,
  });

  // từ Firestore document
  factory PlaylistModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;
    return PlaylistModel(
      id: doc.id,
      title: data['title'],
      coverUrl: data['coverUrl'],
      ownerId: data['ownerId'],
      isSystem: data['isSystem'] ?? false,
      status: data['status'] as String?,
    );
  }
  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'coverUrl': coverUrl,
      'ownerId': ownerId,
      'isSystem': isSystem ?? false,
      'status': status,
    };
  }
}


extension PlaylistModelX on PlaylistModel {
  PlaylistEntity toEntity() {
    return PlaylistEntity(
      id: id,
      title: title ?? '',
      coverUrl: coverUrl,
      ownerId: ownerId,
      isSystem: isSystem ?? false,
      status: status,
    );
  }
}
