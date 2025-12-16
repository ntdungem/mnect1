// import 'package:cloud_firestore/cloud_firestore.dart';

// class SongUpdateRequestModel {
//   final String id;
//   final String type; // create | delete
//   final String status; // pending | approved | rejected
//   final String artistId;
//   final String? userId;

//   // create/delete
//   final String? songId;

//   // create payload
//   final String? title;
//   final String? audioUrl;
//   final String? imageUrl;
//   final int? duration;
//   final int? price;
//   final int? teaserStart;
//   final int? teaserDuration;
//   final DateTime? releaseDate;
//   final String? songType; // single | album-track
//   final List<String>? artists;

//   final String? rejectReason;
//   final DateTime? createdAt;

//   SongUpdateRequestModel({
//     required this.id,
//     required this.type,
//     required this.status,
//     required this.artistId,
//     this.userId,
//     this.songId,
//     this.title,
//     this.audioUrl,
//     this.imageUrl,
//     this.duration,
//     this.price,
//     this.teaserStart,
//     this.teaserDuration,
//     this.releaseDate,
//     this.songType,
//     this.artists,
//     this.rejectReason,
//     this.createdAt,
//   });

//   factory SongUpdateRequestModel.fromFirestore(
//       DocumentSnapshot<Map<String, dynamic>> doc) {
//     final d = doc.data() ?? {};
//     return SongUpdateRequestModel(
//       id: doc.id,
//       type: d['type'] ?? 'create',
//       status: d['status'] ?? 'pending',
//       artistId: d['artistId'] ?? '',
//       userId: d['userId'],
//       songId: d['songId'],
//       title: d['title'],
//       audioUrl: d['audioUrl'],
//       imageUrl: d['imageUrl'],
//       duration: (d['duration'] as num?)?.toInt(),
//       price: (d['price'] as num?)?.toInt(),
//       teaserStart: (d['teaserStart'] as num?)?.toInt(),
//       teaserDuration: (d['teaserDuration'] as num?)?.toInt(),
//       releaseDate: (d['releaseDate'] as Timestamp?)?.toDate(),
//       songType: d['songType'],
//       artists: (d['artists'] as List?)?.map((e) => e.toString()).toList(),
//       rejectReason: d['rejectReason'],
//       createdAt: (d['createdAt'] as Timestamp?)?.toDate(),
//     );
//   }
// }
import 'package:cloud_firestore/cloud_firestore.dart';

class SongUpdateRequestModel {
  final String id;

  /// request action: "create" | "delete"
  final String action;

  final String artistId;
  final String status;
  final String requesterUserId;

  final String? rejectReason;
  final DateTime? createdAt;

  // ====== CREATE fields ======
  final String? title;
  final String?
      songType; // field `type` trong request của bạn (ví dụ: "single")
  final String? albumId;
  final String? approvedSongId;

  final String? audioUrl;
  final String? imageUrl;

  final int? duration;
  final int? price;

  final int? teaserStart;
  final int? teaserDuration;

  final DateTime? releasedDate;

  // ====== DELETE fields ======
  final String? targetSongId;

  SongUpdateRequestModel({
    required this.id,
    required this.action,
    required this.artistId,
    required this.status,
    required this.requesterUserId,
    this.rejectReason,
    this.createdAt,
    this.title,
    this.songType,
    this.albumId,
    this.approvedSongId,
    this.audioUrl,
    this.imageUrl,
    this.duration,
    this.price,
    this.teaserStart,
    this.teaserDuration,
    this.releasedDate,
    this.targetSongId,
  });

  bool get isCreate => action == 'create';
  bool get isDelete => action == 'delete';

  factory SongUpdateRequestModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? <String, dynamic>{};

    // schema của bạn đang dùng `action` (ưu tiên), fallback `type` nếu có doc cũ
    final action =
        (data['action'] ?? data['requestAction'] ?? data['type'] ?? 'create')
            .toString();

    DateTime? _toDate(dynamic v) {
      if (v == null) return null;
      if (v is Timestamp) return v.toDate();
      if (v is DateTime) return v;
      return null;
    }

    int? _toInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is num) return v.toInt();
      return int.tryParse(v.toString());
    }

    return SongUpdateRequestModel(
      id: doc.id,
      action: action,
      artistId: (data['artistId'] ?? '').toString(),
      status: (data['status'] ?? 'pending').toString(),
      requesterUserId:
          (data['requesterUserId'] ?? data['userId'] ?? '').toString(),
      rejectReason: data['rejectReason']?.toString(),
      createdAt: _toDate(data['createdAt']),

      // CREATE
      title: data['title']?.toString(),
      songType: data['type']?.toString(), // "single"...
      albumId: data['albumId']?.toString(),
      approvedSongId: data['approvedSongId']?.toString(),
      audioUrl: data['audioUrl']?.toString(),
      imageUrl: data['imageUrl']?.toString(),
      duration: _toInt(data['duration']),
      price: _toInt(data['price']),
      teaserStart: _toInt(data['teaserStart']),
      teaserDuration: _toInt(data['teaserDuration']),
      releasedDate: _toDate(data['releasedDate']),

      // DELETE
      targetSongId: data['songId']?.toString(),
    );
  }
}
