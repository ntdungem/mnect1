import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:mnect/data/models/channel/channel.dart';

class ChannelFirebaseService {
  ChannelFirebaseService(this._db);
  final FirebaseFirestore _db;

  CollectionReference get _channels => _db.collection('channels');

  Stream<List<ChannelModel>> watchLiveChannels() {
    return _channels
        .where('status', isEqualTo: 'live')
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((q) => q.docs.map(ChannelModel.fromSnap).toList());
  }

  Stream<ChannelModel?> watchChannel(String channelId) {
    return _channels.doc(channelId).snapshots().map((snap) {
      if (!snap.exists) return null;
      return ChannelModel.fromSnap(snap);
    });
  }

  Future<String> createChannelFromPlaylist({
    required String playlistId,
    required String playlistTitle,
    required List<String> songIds,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) throw Exception('Not logged in');
    if (songIds.isEmpty) throw Exception('Playlist empty');
    final userSnap = await _db.collection('users').doc(uid).get();
    final u = userSnap.data() ?? {};
    final hostName = (u['fullname'] ?? u['displayName'] ?? '') as String;

    final doc = _channels.doc();
    await doc.set({
      'hostUid': uid,
      'hostName': hostName,
      'playlistId': playlistId,
      'playlistTitle': playlistTitle,
      'queueSongIds': songIds,
      'currentIndex': 0,
      'currentSongId': songIds.first,
      // 'isPlaying': false,
      // 'startPositionMs': 0,
      // 'startedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'live',
    });

    return doc.id;
  }

  Future<void> endChannel(String channelId) async {
    await _channels.doc(channelId).update({
      'status': 'ended',
      'isPlaying': false,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updatePlayback(
    String channelId, {
    required String currentSongId,
    required int currentIndex,
    required bool isPlaying,
    required int startPositionMs,
    required bool bumpStartedAt, // true khi play/resume/seek/next
  }) async {
    await _channels.doc(channelId).update({
      'currentSongId': currentSongId,
      'currentIndex': currentIndex,
      'isPlaying': isPlaying,
      'startPositionMs': startPositionMs,
      if (bumpStartedAt) 'startedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // ===== Presence =====
  Future<void> joinChannelPresence(String channelId) async {
    // final u = FirebaseAuth.instance.currentUser;
    // final uid = u?.uid ?? '';
    // if (uid.isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    // final ref = _channels.doc(channelId).collection('participants').doc(uid);
    // await ref.set({
    //   'uid': uid,
    //   'displayName': u?.displayName,
    //   'avatarUrl': u?.photoURL ?? '',
    //   'joinedAt': FieldValue.serverTimestamp(),
    //   'lastActiveAt': FieldValue.serverTimestamp(),
    // }, SetOptions(merge: true));
    final userSnap = await _db.collection('users').doc(uid).get();
    final u = userSnap.data() ?? <String, dynamic>{};

    final displayName =
        (u['fullname'] ?? u['displayName'] ?? u['name'] ?? '') as String;
    final avatarUrl =
        (u['avatarUrl'] ?? u['photoUrl'] ?? u['imageUrl'] ?? '') as String;

    final ref = _db
        .collection('channels')
        .doc(channelId)
        .collection('participants')
        .doc(uid);

    await ref.set({
      'uid': uid,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'joinedAt': FieldValue.serverTimestamp(),
      'lastActiveAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // Future<void> heartbeat(String channelId) async {
  //   final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  //   if (uid.isEmpty) return;
  //   final ref = _channels.doc(channelId).collection('participants').doc(uid);
  //   await ref.set({
  //     'uid': uid,
  //     'lastActiveAt': FieldValue.serverTimestamp(),
  //   }, SetOptions(merge: true));
  // }
  Future<void> heartbeat(String channelId) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) return;

    await _db
        .collection('channels')
        .doc(channelId)
        .collection('participants')
        .doc(uid)
        .set({'lastActiveAt': FieldValue.serverTimestamp()},
            SetOptions(merge: true));
  }

  Stream<List<ChannelParticipantModel>> watchParticipants(String channelId) {
    return _channels
        .doc(channelId)
        .collection('participants')
        .snapshots()
        .map((q) => q.docs.map(ChannelParticipantModel.fromSnap).toList());
  }
}
