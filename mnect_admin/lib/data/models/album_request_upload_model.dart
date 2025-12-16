// import 'package:cloud_firestore/cloud_firestore.dart';

// class AlbumTrackRequestModel {
//   final String title;
//   final String audioUrl;
//   final String? imageUrl; // có thể rỗng để dùng cover album
//   final int duration;
//   final int? price;
//   final int teaserStart;
//   final int teaserDuration;
//   final List<String>? artistIds;

//   const AlbumTrackRequestModel({
//     required this.title,
//     required this.audioUrl,
//     this.imageUrl,
//     required this.duration,
//     this.price,
//     required this.teaserStart,
//     required this.teaserDuration,
//     this.artistIds,
//   });

//   factory AlbumTrackRequestModel.fromMap(Map<String, dynamic> m) {
//     return AlbumTrackRequestModel(
//       title: (m['title'] ?? '').toString(),
//       audioUrl: (m['audioUrl'] ?? '').toString(),
//       imageUrl: (m['imageUrl'] ?? '').toString(),
//       duration: (m['duration'] as num?)?.toInt() ?? 0,
//       price: (m['price'] as num?)?.toInt(),
//       teaserStart: (m['teaserStart'] as num?)?.toInt() ?? 0,
//       teaserDuration: (m['teaserDuration'] as num?)?.toInt() ?? 30,
//       artistIds: (m['artists'] as List<dynamic>? ?? [])
//           .map((e) => e as String)
//           .toList(),
//     );
//   }

//   Map<String, dynamic> toMap() => {
//         'title': title,
//         'audioUrl': audioUrl,
//         'imageUrl': imageUrl ?? '',
//         'duration': duration,
//         'price': price,
//         'teaserStart': teaserStart,
//         'teaserDuration': teaserDuration,
//         'artists': artistIds,
//       };
// }

// class AlbumUpdateRequestModel {
//   final String id;
//   final String action; // create | delete
//   final String status; // pending | approved | rejected
//   final String artistId;
//   final String requesterUserId;

//   final String? title;
//   final String? coverUrl;
//   final DateTime? releaseDate;
//   final List<AlbumTrackRequestModel> tracks;

//   final String? targetAlbumId;

//   final String? rejectReason;
//   final DateTime? createdAt;

//   final String? approvedAlbumId;
//   final List<String> approvedSongIds;

//   const AlbumUpdateRequestModel({
//     required this.id,
//     required this.action,
//     required this.status,
//     required this.artistId,
//     required this.requesterUserId,
//     required this.tracks,
//     this.title,
//     this.coverUrl,
//     this.releaseDate,
//     this.targetAlbumId,
//     this.rejectReason,
//     this.createdAt,
//     this.approvedAlbumId,
//     required this.approvedSongIds,
//   });

//   factory AlbumUpdateRequestModel.fromFirestore(
//     DocumentSnapshot<Map<String, dynamic>> doc,
//   ) {
//     final d = doc.data() ?? <String, dynamic>{};

//     DateTime? _dt(dynamic v) => v is Timestamp ? v.toDate() : null;

//     final rawTracks = (d['tracks'] as List<dynamic>? ?? const [])
//         .whereType<Map<String, dynamic>>()
//         .map(AlbumTrackRequestModel.fromMap)
//         .toList();

//     return AlbumUpdateRequestModel(
//       id: doc.id,
//       action: (d['action'] ?? '').toString(),
//       status: (d['status'] ?? '').toString(),
//       artistId: (d['artistId'] ?? '').toString(),
//       requesterUserId: (d['requesterUserId'] ?? '').toString(),
//       title: (d['title'] ?? '').toString(),
//       coverUrl: (d['coverUrl'] ?? '').toString(),
//       releaseDate: _dt(d['releaseDate']),
//       tracks: rawTracks,
//       targetAlbumId: (d['targetAlbumId'] ?? '').toString(),
//       rejectReason: (d['rejectReason'] ?? '').toString(),
//       createdAt: _dt(d['createdAt']),
//       approvedAlbumId: (d['approvedAlbumId'] ?? '').toString(),
//       approvedSongIds: (d['approvedSongIds'] as List<dynamic>? ?? const [])
//           .map((e) => e.toString())
//           .toList(),
//     );
//   }
// }
import 'package:cloud_firestore/cloud_firestore.dart';

class AlbumUpdateRequestModel {
  final String id;
  final String action;
  final String status;
  final String requesterUserId;
  final String artistId;

  /// ✅ NEW: artists cho album (ids)
  final List<String> albumArtistIds;

  final String? targetAlbumId;

  final String title;
  final String coverUrl;
  final DateTime? releaseDate;

  final List<AlbumTrackRequestModel> tracks;

  final String? approvedAlbumId;
  final List<String> approvedSongIds;
  final DateTime? createdAt;
  final String? rejectReason;

  AlbumUpdateRequestModel({
    required this.id,
    required this.action,
    required this.status,
    required this.requesterUserId,
    required this.artistId,
    required this.albumArtistIds,
    required this.title,
    required this.coverUrl,
    required this.releaseDate,
    required this.tracks,
    required this.approvedAlbumId,
    required this.approvedSongIds,
    required this.createdAt,
    required this.rejectReason,
    required this.targetAlbumId,
  });

  factory AlbumUpdateRequestModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final d = doc.data() ?? <String, dynamic>{};

    final createdAtTs = d['createdAt'];
    DateTime? createdAt;
    if (createdAtTs is Timestamp) createdAt = createdAtTs.toDate();

    final releaseTs = d['releaseDate'];
    DateTime? releaseDate;
    if (releaseTs is Timestamp) releaseDate = releaseTs.toDate();

    final rawTracks = (d['tracks'] as List<dynamic>? ?? const []);
    final tracks = rawTracks
        .map((e) => AlbumTrackRequestModel.fromMap(
              (e as Map).cast<String, dynamic>(),
            ))
        .toList();

    // ✅ album artists: đọc cả 'artists' hoặc legacy 'artistIds'
    final albumArtistsRaw = (d['artists'] as List<dynamic>?) ??
        (d['artistIds'] as List<dynamic>?) ??
        const <dynamic>[];

    final albumArtistIds = albumArtistsRaw.map((e) => e.toString()).toList();

    final approvedSongIdsRaw =
        (d['approvedSongIds'] as List<dynamic>?) ?? const [];
    final approvedSongIds =
        approvedSongIdsRaw.map((e) => e.toString()).toList();

    return AlbumUpdateRequestModel(
      id: doc.id,
      action: (d['action'] ?? '').toString(),
      status: (d['status'] ?? '').toString(),
      requesterUserId: (d['requesterUserId'] ?? '').toString(),
      artistId: (d['artistId'] ?? '').toString(),
      albumArtistIds: albumArtistIds,
      title: (d['title'] ?? '').toString(),
      coverUrl: (d['coverUrl'] ?? '').toString(),
      releaseDate: releaseDate,
      tracks: tracks,
      approvedAlbumId: (d['approvedAlbumId'] as String?)?.toString(),
      approvedSongIds: approvedSongIds,
      createdAt: createdAt,
      rejectReason: (d['rejectReason'] as String?)?.toString(),
      targetAlbumId: (d['targetAlbumId'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'action': action,
      'status': status,
      'requesterUserId': requesterUserId,
      'artistId': artistId,

      // ✅ KEY CHUẨN
      'artists': albumArtistIds,

      'title': title,
      'coverUrl': coverUrl,
      'releaseDate':
          releaseDate != null ? Timestamp.fromDate(releaseDate!) : null,
      'tracks': tracks.map((e) => e.toMap()).toList(),
      'approvedAlbumId': approvedAlbumId ?? '',
      'approvedSongIds': approvedSongIds,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : null,
      'rejectReason': rejectReason,
    };
  }
}

class AlbumTrackRequestModel {
  final String title;
  final String audioUrl;
  final int duration;
  final String imageUrl;
  final int price;
  final int teaserStart;
  final int teaserDuration;

  /// ✅ artists ids
  final List<String> artistIds;

  AlbumTrackRequestModel({
    required this.title,
    required this.audioUrl,
    required this.duration,
    required this.imageUrl,
    required this.price,
    required this.teaserStart,
    required this.teaserDuration,
    required this.artistIds,
  });

  factory AlbumTrackRequestModel.fromMap(Map<String, dynamic> m) {
    // ✅ đọc cả key chuẩn 'artists' và legacy 'artistIds'
    final rawArtists = (m['artists'] as List<dynamic>?) ??
        (m['artistIds'] as List<dynamic>?) ??
        const <dynamic>[];

    return AlbumTrackRequestModel(
      title: (m['title'] ?? '').toString(),
      audioUrl: (m['audioUrl'] ?? '').toString(),
      duration: (m['duration'] as num?)?.toInt() ?? 0,
      imageUrl: (m['imageUrl'] ?? '').toString(),
      price: (m['price'] as num?)?.toInt() ?? 0,
      teaserStart: (m['teaserStart'] as num?)?.toInt() ?? 0,
      teaserDuration: (m['teaserDuration'] as num?)?.toInt() ?? 30,
      artistIds: rawArtists.map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'audioUrl': audioUrl,
      'duration': duration,
      'imageUrl': imageUrl,
      'price': price,
      'teaserStart': teaserStart,
      'teaserDuration': teaserDuration,

      // ✅ KEY CHUẨN
      'artists': artistIds,
    };
  }
}
