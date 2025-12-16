import 'package:cloud_firestore/cloud_firestore.dart';

class ChannelModel {
  final String id;
  final String hostUid;
  final String? hostName;

  final String playlistId;
  final String? playlistTitle;

  final List<String> queueSongIds;
  final int currentIndex;
  final String currentSongId;

  final bool isPlaying;
  final int startPositionMs;
  final Timestamp? startedAt;

  final String status;

  ChannelModel({
    required this.id,
    required this.hostUid,
    required this.playlistId,
    required this.queueSongIds,
    required this.currentIndex,
    required this.currentSongId,
    required this.isPlaying,
    required this.startPositionMs,
    required this.status,
    this.startedAt,
    this.hostName,
    this.playlistTitle,
  });

  factory ChannelModel.fromSnap(DocumentSnapshot snap) {
    final data = (snap.data() as Map<String, dynamic>? ?? {});
    return ChannelModel(
      id: snap.id,
      hostUid: (data['hostUid'] ?? '') as String,
      hostName: data['hostName'] as String?,
      playlistId: (data['playlistId'] ?? '') as String,
      playlistTitle: data['playlistTitle'] as String?,
      queueSongIds: (data['queueSongIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      currentIndex: (data['currentIndex'] ?? 0) as int,
      currentSongId: (data['currentSongId'] ?? '') as String,
      isPlaying: (data['isPlaying'] ?? false) as bool,
      startPositionMs: (data['startPositionMs'] ?? 0) as int,
      startedAt: data['startedAt'] as Timestamp?,
      status: (data['status'] ?? 'live') as String,
    );
  }
}

class ChannelParticipantModel {
  final String uid;
  final String? displayName;
  final String? avatarUrl;
  final Timestamp? joinedAt;
  final Timestamp? lastActiveAt;

  ChannelParticipantModel({
    required this.uid,
    this.displayName,
    this.avatarUrl,
    this.joinedAt,
    this.lastActiveAt,
  });

  factory ChannelParticipantModel.fromSnap(DocumentSnapshot snap) {
    final data = (snap.data() as Map<String, dynamic>? ?? {});
    return ChannelParticipantModel(
      uid: (data['uid'] ?? snap.id) as String,
      displayName: data['displayName'] as String?,
      avatarUrl: data['avatarUrl'] as String?,
      joinedAt: data['joinedAt'] as Timestamp?,
      lastActiveAt: data['lastActiveAt'] as Timestamp?,
    );
  }
}
