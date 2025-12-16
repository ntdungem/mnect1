import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/data/models/channel/channel.dart';
import 'package:mnect/data/sources/channel/channel_firebase_service.dart';

import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';

import 'channel_room_state.dart';

// ======== Helper fetch songs by ids (MVP) ========
// Bạn có thể thay bằng repository/usecase hiện có nếu muốn.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:mnect/data/models/songs/song.dart' as m;

class ChannelRoomCubit extends Cubit<ChannelRoomState> {
  ChannelRoomCubit({
    required this.channelId,
    required this.service,
    required this.songPlayerCubit,
    required this.db,
  }) : super(ChannelRoomState.initial());

  final String channelId;
  final ChannelFirebaseService service;
  final SongPlayerCubit songPlayerCubit;
  final FirebaseFirestore db;

  StreamSubscription<ChannelModel?>? _channelSub;
  StreamSubscription<List<ChannelParticipantModel>>? _participantsSub;

  Timer? _heartbeatTimer;
  Timer? _driftTimer;
  Timer? _hostSyncTimer;

  // listener sync guard
  bool _applyingRemote = false;
  ChannelModel? _pendingChannel;
  bool _pendingApplyPlayback = true;


  // cache queue songs
  List<String> _lastQueueIds = const [];
  List<SongEntity> _queueSongs = const [];

  @override
  Future<void> close() async {
    _heartbeatTimer?.cancel();
    _driftTimer?.cancel();
    _hostSyncTimer?.cancel();
    await _channelSub?.cancel();
    await _participantsSub?.cancel();

    // leave channel: bật lại local stream count
    songPlayerCubit.setRemoteControlled(
        enabled: false, allowLocalControl: true);
    songPlayerCubit.setLocalStreamCountEnabled(true);

    return super.close();
  }

  Future<void> init() async {
    try {
      // presence join
      await service.joinChannelPresence(channelId);
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 20), (_) {
        service.heartbeat(channelId);
      });

      // participants realtime
      _participantsSub = service.watchParticipants(channelId).listen((list) {
        final now = DateTime.now();
        final online = list.where((p) {
          final t = p.lastActiveAt?.toDate();
          if (t == null) return false;
          return now.difference(t).inSeconds <= 45;
        }).length;

        emit(state.copyWith(onlineCount: online));
      });

      // channel realtime
      _channelSub = service.watchChannel(channelId).listen((ch) async {
        if (ch == null) {
          emit(state.copyWith(
            loading: false,
            syncStatus: ChannelSyncStatus.error,
            error: 'Channel not found',
          ));
          return;
        }

        final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
        final isHost = uid.isNotEmpty && uid == ch.hostUid;
        songPlayerCubit.setRemoteControlled(
          enabled: true,
          allowLocalControl: isHost, // host được bấm, listener bị khóa
        );

        print(
            '[Channel:$channelId] SNAP uid=$uid hostUid=${ch.hostUid} isHost=$isHost '
            'isPlaying=${ch.isPlaying} idx=${ch.currentIndex} song=${ch.currentSongId} '
            'posMs=${ch.startPositionMs} startedAt=${ch.startedAt}');


        emit(state.copyWith(
          loading: false,
          isHost: isHost,
          channel: ch,
          syncStatus: ChannelSyncStatus.synced,
        ));

        // Disable local stream count while in channel (both host & listener)
        songPlayerCubit.setLocalStreamCountEnabled(false);

        // if (!isHost) {
        //   await _applyRemotePlayback(ch);
        // } else {
        //   _ensureHostAutoTrackSync();
        // }
        // if (isHost) {
        //   // ✅ host cũng phải load queue để có currentSong/duration/UI
        //   await _applyRemotePlayback(ch, applyPlayback: false);
        //   _ensureHostAutoTrackSync();
        // } else {
        //   await _applyRemotePlayback(ch, applyPlayback: true);
        // }
        // host cũng load queue để UI/duration/currentSong đúng
        await _applyRemotePlayback(ch, applyPlayback: !isHost);

        if (isHost) {
          _ensureHostAutoTrackSync();
        }


      });
    } catch (e) {
      emit(state.copyWith(
        loading: false,
        syncStatus: ChannelSyncStatus.error,
        error: e.toString(),
      ));
    }
  }

  // =============================
  // Host controls (UI gọi các hàm này)
  // =============================

  // Future<void> hostTogglePlayPause() async {
  //   final ch = state.channel;
  //   if (ch == null || !state.isHost) return;

  //   final nowPosMs = songPlayerCubit.state.position.inMilliseconds;
  //   final isPlaying = songPlayerCubit.state.isPlaying;

  //   // Toggle local first
  //   await songPlayerCubit.togglePlayPause();

  //   // Now write server-anchored state
  //   final newPlaying = !isPlaying;
  //   await service.updatePlayback(
  //     channelId,
  //     currentSongId: ch.currentSongId,
  //     currentIndex: ch.currentIndex,
  //     isPlaying: newPlaying,
  //     startPositionMs: nowPosMs,
  //     bumpStartedAt: newPlaying, // only bump when start/resume
  //   );

  //   if (newPlaying) {
  //     await _hostCountStreamSnapshot(); // track started/resumed => snapshot
  //   }
  // }
  Future<void> hostTogglePlayPause() async {
    final ch = state.channel;
    if (ch == null || !state.isHost) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final nowPosMs = songPlayerCubit.state.position.inMilliseconds;
    final wasPlaying = songPlayerCubit.state.isPlaying;
    final newPlaying = !wasPlaying;

    print('[Channel:$channelId] HOST Toggle uid=$uid hostUid=${ch.hostUid}');
    print(
        '[Channel:$channelId] before wasPlaying=$wasPlaying nowPosMs=$nowPosMs '
        'songId=${ch.currentSongId} idx=${ch.currentIndex}');

    try {
      await songPlayerCubit.togglePlayPause();

      print('[Channel:$channelId] local toggled -> newPlaying=$newPlaying');

      await service.updatePlayback(
        channelId,
        currentSongId: ch.currentSongId,
        currentIndex: ch.currentIndex,
        isPlaying: newPlaying,
        startPositionMs: nowPosMs,
        bumpStartedAt: newPlaying,
      );

      print('[Channel:$channelId] ✅ updatePlayback OK (PLAY/PAUSE)');

      final doc = await db.collection('channels').doc(channelId).get();
      final data = doc.data();
      print('[Channel:$channelId] 📌 readback '
          'isPlaying=${data?['isPlaying']} '
          'songId=${data?['currentSongId']} idx=${data?['currentIndex']} '
          'posMs=${data?['startPositionMs']} updatedAt=${data?['updatedAt']}');

      if (newPlaying) {
        await _hostCountStreamSnapshot();
        print('[Channel:$channelId] ✅ stream snapshot done');
      }
    } catch (e, st) {
      print('[Channel:$channelId] ❌ updatePlayback FAIL (PLAY/PAUSE): $e');
      print(st);
    }
  }


  // Future<void> hostSeek(Duration pos) async {
  //   final ch = state.channel;
  //   if (ch == null || !state.isHost) return;

  //   await songPlayerCubit.seek(pos);

  //   await service.updatePlayback(
  //     channelId,
  //     currentSongId: ch.currentSongId,
  //     currentIndex: ch.currentIndex,
  //     isPlaying: songPlayerCubit.state.isPlaying,
  //     startPositionMs: pos.inMilliseconds,
  //     bumpStartedAt:
  //         songPlayerCubit.state.isPlaying, // bump when seeking while playing
  //   );
  // }
  Future<void> hostSeek(Duration pos) async {
    final ch = state.channel;
    if (ch == null || !state.isHost) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final playing = songPlayerCubit.state.isPlaying;

    print('[Channel:$channelId] HOST Seek uid=$uid hostUid=${ch.hostUid}');
    print(
        '[Channel:$channelId] seekToMs=${pos.inMilliseconds} playing=$playing '
        'songId=${ch.currentSongId} idx=${ch.currentIndex}');

    try {
      await songPlayerCubit.seek(pos);

      await service.updatePlayback(
        channelId,
        currentSongId: ch.currentSongId,
        currentIndex: ch.currentIndex,
        isPlaying: songPlayerCubit.state.isPlaying,
        startPositionMs: pos.inMilliseconds,
        bumpStartedAt: songPlayerCubit.state.isPlaying,
      );

      print('[Channel:$channelId] ✅ updatePlayback OK (SEEK)');

      final doc = await db.collection('channels').doc(channelId).get();
      final data = doc.data();
      print('[Channel:$channelId] 📌 readback '
          'isPlaying=${data?['isPlaying']} '
          'songId=${data?['currentSongId']} idx=${data?['currentIndex']} '
          'posMs=${data?['startPositionMs']} updatedAt=${data?['updatedAt']}');
    } catch (e, st) {
      print('[Channel:$channelId] ❌ updatePlayback FAIL (SEEK): $e');
      print(st);
    }
  }


  // Future<void> hostNext() async {
  //   final ch = state.channel;
  //   if (ch == null || !state.isHost) return;

  //   await songPlayerCubit.playNext();

  //   final newSong = songPlayerCubit.currentSong;
  //   if (newSong == null) return;

  //   final newIndex = songPlayerCubit.currentIndex;

  //   await service.updatePlayback(
  //     channelId,
  //     currentSongId: newSong.id,
  //     currentIndex: newIndex,
  //     isPlaying: true,
  //     startPositionMs: 0,
  //     bumpStartedAt: true,
  //   );

  //   await _hostCountStreamSnapshot();
  // }
  Future<void> hostNext() async {
    final ch = state.channel;
    if (ch == null || !state.isHost) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    print('[Channel:$channelId] HOST Next uid=$uid hostUid=${ch.hostUid}');
    print('[Channel:$channelId] before idx=${songPlayerCubit.currentIndex} '
        'song=${songPlayerCubit.currentSong?.id}');

    try {
      await songPlayerCubit.playNext();

      final newSong = songPlayerCubit.currentSong;
      if (newSong == null) {
        print('[Channel:$channelId] ❌ newSong is null after playNext()');
        return;
      }

      final newIndex = songPlayerCubit.currentIndex;

      print('[Channel:$channelId] after idx=$newIndex song=${newSong.id}');

      await service.updatePlayback(
        channelId,
        currentSongId: newSong.id,
        currentIndex: newIndex,
        isPlaying: true,
        startPositionMs: 0,
        bumpStartedAt: true,
      );

      print('[Channel:$channelId] ✅ updatePlayback OK (NEXT)');

      final doc = await db.collection('channels').doc(channelId).get();
      final data = doc.data();
      print('[Channel:$channelId] 📌 readback '
          'isPlaying=${data?['isPlaying']} '
          'songId=${data?['currentSongId']} idx=${data?['currentIndex']} '
          'posMs=${data?['startPositionMs']} updatedAt=${data?['updatedAt']}');

      await _hostCountStreamSnapshot();
      print('[Channel:$channelId] ✅ stream snapshot done');
    } catch (e, st) {
      print('[Channel:$channelId] ❌ updatePlayback FAIL (NEXT): $e');
      print(st);
    }
  }


  // Future<void> hostPrev() async {
  //   final ch = state.channel;
  //   if (ch == null || !state.isHost) return;

  //   await songPlayerCubit.playPrevious();

  //   final newSong = songPlayerCubit.currentSong;
  //   if (newSong == null) return;

  //   final newIndex = songPlayerCubit.currentIndex;

  //   await service.updatePlayback(
  //     channelId,
  //     currentSongId: newSong.id,
  //     currentIndex: newIndex,
  //     isPlaying: true,
  //     startPositionMs: 0,
  //     bumpStartedAt: true,
  //   );

  //   await _hostCountStreamSnapshot();
  // }
  Future<void> hostPrev() async {
    final ch = state.channel;
    if (ch == null || !state.isHost) return;

    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    print('[Channel:$channelId] HOST Prev uid=$uid hostUid=${ch.hostUid}');
    print('[Channel:$channelId] before idx=${songPlayerCubit.currentIndex} '
        'song=${songPlayerCubit.currentSong?.id}');

    try {
      await songPlayerCubit.playPrevious();

      final newSong = songPlayerCubit.currentSong;
      if (newSong == null) {
        print('[Channel:$channelId] ❌ newSong is null after playPrevious()');
        return;
      }

      final newIndex = songPlayerCubit.currentIndex;

      print('[Channel:$channelId] after idx=$newIndex song=${newSong.id}');

      await service.updatePlayback(
        channelId,
        currentSongId: newSong.id,
        currentIndex: newIndex,
        isPlaying: true,
        startPositionMs: 0,
        bumpStartedAt: true,
      );

      print('[Channel:$channelId] ✅ updatePlayback OK (PREV)');

      final doc = await db.collection('channels').doc(channelId).get();
      final data = doc.data();
      print('[Channel:$channelId] 📌 readback '
          'isPlaying=${data?['isPlaying']} '
          'songId=${data?['currentSongId']} idx=${data?['currentIndex']} '
          'posMs=${data?['startPositionMs']} updatedAt=${data?['updatedAt']}');

      await _hostCountStreamSnapshot();
      print('[Channel:$channelId] ✅ stream snapshot done');
    } catch (e, st) {
      print('[Channel:$channelId] ❌ updatePlayback FAIL (PREV): $e');
      print(st);
    }
  }


  Future<void> hostEndChannel() async {
    if (!state.isHost) return;
    await service.endChannel(channelId);
  }

  // =============================
  // Listener: apply remote playback
  // =============================
  // Future<void> _applyRemotePlayback(ChannelModel ch) async {
  // Future<void> _applyRemotePlayback(
  //   ChannelModel ch, {
  //   required bool applyPlayback, // listener=true, host=false
  // }) async {

  //   if (_applyingRemote) return;
  //   _applyingRemote = true;

  //   try {
  //     // 1) Ensure queue loaded (songs)
  //     if (_lastQueueIds.join(',') != ch.queueSongIds.join(',')) {
  //       _lastQueueIds = List<String>.from(ch.queueSongIds);
  //       _queueSongs = await _fetchSongsByIds(_lastQueueIds);

  //       // set queue and jump to currentIndex
  //       await songPlayerCubit.setQueueAndPlay(
  //         queue: _queueSongs,
  //         initialIndex: ch.currentIndex.clamp(0, _queueSongs.length - 1),
  //         isRadio: false,
  //         autoPlay: false,
  //       );

  //       // Immediately apply playing/position after loading
  //       await _applyRemotePlayPauseAndSeek(ch);
  //     } else {
  //       // 2) Same queue => maybe song index changed
  //       final localId = songPlayerCubit.currentSong?.id;
  //       if (localId != ch.currentSongId) {
  //         // jump to that index (by rebuilding queue is easiest & safe)
  //         final idx = ch.currentIndex.clamp(0, _queueSongs.length - 1);
  //         await songPlayerCubit.setQueueAndPlay(
  //           queue: _queueSongs,
  //           initialIndex: idx,
  //           isRadio: false,
  //           autoPlay: false,
  //         );
  //         await _applyRemotePlayPauseAndSeek(ch);
  //       } else {
  //         // 3) Same song => just sync pause/play + drift correction
  //         await _applyRemotePlayPauseAndSeek(ch);
  //       }
  //     }

  //     _startDriftCorrection(ch);
  //   } finally {
  //     _applyingRemote = false;
  //   }
  // }
  // Future<void> _applyRemotePlayback(
  //   ChannelModel ch, {
  //   required bool applyPlayback, // listener=true, host=false
  // }) async {
  //   if (_applyingRemote) return;
  //   _applyingRemote = true;

  //   try {
  //     // ===== 1) Ensure queue loaded (songs) =====
  //     if (_lastQueueIds.join(',') != ch.queueSongIds.join(',')) {
  //       _lastQueueIds = List<String>.from(ch.queueSongIds);
  //       _queueSongs = await _fetchSongsByIds(_lastQueueIds);

  //       await songPlayerCubit.setQueueAndPlay(
  //         queue: _queueSongs,
  //         initialIndex: ch.currentIndex.clamp(0, _queueSongs.length - 1),
  //         isRadio: false,
  //         autoPlay: false, // ✅ chỉ load
  //       );

  //       if (!applyPlayback) return;

  //       // Listener: apply play/pause/seek after load
  //       await _applyRemotePlayPauseAndSeek(ch);
  //       _startDriftCorrection(ch);
  //       return;
  //     }

  //     // ===== 2) Same queue => maybe song index changed =====
  //     final localId = songPlayerCubit.currentSong?.id;
  //     if (localId != ch.currentSongId) {
  //       final idx = ch.currentIndex.clamp(0, _queueSongs.length - 1);

  //       await songPlayerCubit.setQueueAndPlay(
  //         queue: _queueSongs,
  //         initialIndex: idx,
  //         isRadio: false,
  //         autoPlay: false, // ✅ chỉ load
  //       );

  //       if (!applyPlayback) return;

  //       await _applyRemotePlayPauseAndSeek(ch);
  //       _startDriftCorrection(ch);
  //       return;
  //     }

  //     // ===== 3) Same song =====
  //     if (!applyPlayback) return;

  //     await _applyRemotePlayPauseAndSeek(ch);
  //     _startDriftCorrection(ch);
  //   } finally {
  //     _applyingRemote = false;
  //   }
  // }
  // Future<void> _applyRemotePlayback(
  //   ChannelModel ch, {
  //   required bool applyPlayback, // listener=true, host=false
  // }) async {
  //   // ✅ nếu đang apply snapshot khác, đừng drop -> lưu snapshot mới nhất
  //   if (_applyingRemote) {
  //     _pendingChannel = ch;
  //     _pendingApplyPlayback = applyPlayback;
  //     print('[Channel:$channelId] 🔁 pending snapshot saved '
  //         'isPlaying=${ch.isPlaying} idx=${ch.currentIndex} song=${ch.currentSongId}');
  //     return;
  //   }

  //   _applyingRemote = true;

  //   try {
  //     // 1) Ensure queue loaded (songs)
  //     if (_lastQueueIds.join(',') != ch.queueSongIds.join(',')) {
  //       _lastQueueIds = List<String>.from(ch.queueSongIds);
  //       _queueSongs = await _fetchSongsByIds(_lastQueueIds);

  //       await songPlayerCubit.setQueueAndPlay(
  //         queue: _queueSongs,
  //         initialIndex: ch.currentIndex.clamp(0, _queueSongs.length - 1),
  //         isRadio: false,
  //         autoPlay: false,
  //       );

  //       if (applyPlayback) {
  //         await _applyRemotePlayPauseAndSeek(ch);
  //         _startDriftCorrection(ch);
  //       }
  //       return;
  //     }

  //     // 2) Same queue => maybe song index changed
  //     final localId = songPlayerCubit.currentSong?.id;
  //     if (localId != ch.currentSongId) {
  //       final idx = ch.currentIndex.clamp(0, _queueSongs.length - 1);

  //       await songPlayerCubit.setQueueAndPlay(
  //         queue: _queueSongs,
  //         initialIndex: idx,
  //         isRadio: false,
  //         autoPlay: false,
  //       );

  //       if (applyPlayback) {
  //         await _applyRemotePlayPauseAndSeek(ch);
  //         _startDriftCorrection(ch);
  //       }
  //       return;
  //     }

  //     // 3) Same song => just sync pause/play + drift correction
  //     if (applyPlayback) {
  //       await _applyRemotePlayPauseAndSeek(ch);
  //       _startDriftCorrection(ch);
  //     }
  //   } finally {
  //     _applyingRemote = false;

  //     // ✅ apply snapshot mới nhất nếu có pending
  //     final pending = _pendingChannel;
  //     if (pending != null && !isClosed) {
  //       _pendingChannel = null;
  //       final pendingApply = _pendingApplyPlayback;

  //       print('[Channel:$channelId] ✅ applying pending snapshot '
  //           'isPlaying=${pending.isPlaying} idx=${pending.currentIndex} song=${pending.currentSongId}');

  //       await _applyRemotePlayback(pending, applyPlayback: pendingApply);
  //     }
  //   }
  // }

  Future<void> _applyRemotePlayback(
    ChannelModel ch, {
    required bool applyPlayback, // listener=true, host=false
  }) async {
    if (_applyingRemote) {
      _pendingChannel = ch;
      _pendingApplyPlayback = applyPlayback;
      return;
    }

    _applyingRemote = true;

    try {
      // 1) Load queue nếu thay đổi
      if (_lastQueueIds.join(',') != ch.queueSongIds.join(',')) {
        _lastQueueIds = List<String>.from(ch.queueSongIds);
        _queueSongs = await _fetchSongsByIds(_lastQueueIds);

        await songPlayerCubit.setQueueAndPlay(
          queue: _queueSongs,
          initialIndex: ch.currentIndex.clamp(0, _queueSongs.length - 1),
          isRadio: false,
          autoPlay: false, // ✅ luôn load thôi
        );

        if (applyPlayback) {
          await _applyRemotePlayPauseAndSeek(ch);
          _startDriftCorrection();
        }
        return;
      }

      // 2) Queue không đổi nhưng song đổi
      final localId = songPlayerCubit.currentSong?.id;
      if (localId != ch.currentSongId) {
        final idx = ch.currentIndex.clamp(0, _queueSongs.length - 1);

        await songPlayerCubit.setQueueAndPlay(
          queue: _queueSongs,
          initialIndex: idx,
          isRadio: false,
          autoPlay: false,
        );

        if (applyPlayback) {
          await _applyRemotePlayPauseAndSeek(ch);
          _startDriftCorrection();
        }
        return;
      }

      // 3) Cùng song -> chỉ sync play/pause/seek
      if (applyPlayback) {
        await _applyRemotePlayPauseAndSeek(ch);
        _startDriftCorrection();
      }
    } finally {
      _applyingRemote = false;

      final p = _pendingChannel;
      if (p != null && !isClosed) {
        _pendingChannel = null;
        await _applyRemotePlayback(p, applyPlayback: _pendingApplyPlayback);
      }
    }
  }





  // Future<void> _applyRemotePlayPauseAndSeek(ChannelModel ch) async {
  //   final targetMs = _computeTargetPositionMs(ch);

  //   // Seek if too far off
  //   final localPosMs = songPlayerCubit.state.position.inMilliseconds;
  //   final delta = (targetMs - localPosMs).abs();
  //   if (delta > 700) {
  //     emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
  //     await songPlayerCubit.seek(Duration(milliseconds: targetMs));
  //     emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
  //   }

  //   // Apply play/pause
  //   final localPlaying = songPlayerCubit.state.isPlaying;
  //   if (ch.isPlaying != localPlaying) {
  //     await songPlayerCubit.togglePlayPause();
  //   }
  // }
  // Future<void> _applyRemotePlayPauseAndSeek(ChannelModel ch) async {
  //   // Cubit có thể bị dispose trong lúc await => chặn emit
  //   if (isClosed) return;

  //   final targetMs = _computeTargetPositionMs(ch);

  //   // Seek if too far off
  //   final localPosMs = songPlayerCubit.state.position.inMilliseconds;
  //   final delta = (targetMs - localPosMs).abs();

  //   if (delta > 700) {
  //     if (!isClosed) {
  //       emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
  //     }

  //     await songPlayerCubit.seek(Duration(milliseconds: targetMs));

  //     if (!isClosed) {
  //       emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
  //     }
  //   }

  //   // Apply play/pause (listener only — hàm này chỉ được gọi khi applyPlayback=true)
  //   final localPlaying = songPlayerCubit.state.isPlaying;
  //   if (ch.isPlaying != localPlaying) {
  //     await songPlayerCubit.togglePlayPause();
  //   }
  // }
  // Future<void> _applyRemotePlayPauseAndSeek(ChannelModel ch) async {
  //   if (isClosed) return;

  //   // 1) Nếu remote pause -> ép pause trước
  //   if (!ch.isPlaying) {
  //     await songPlayerCubit.forcePause();
  //   }

  //   // 2) Seek tới đúng vị trí (sync giây)
  //   final targetMs = _computeTargetPositionMs(ch);
  //   final localPosMs = songPlayerCubit.state.position.inMilliseconds;
  //   final delta = (targetMs - localPosMs).abs();

  //   if (delta > 300) {
  //     if (!isClosed)
  //       emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
  //     await songPlayerCubit.forceSeek(Duration(milliseconds: targetMs));
  //     if (!isClosed) emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
  //   }

  //   // 3) Nếu remote play -> play sau khi seek
  //   if (ch.isPlaying) {
  //     await songPlayerCubit.forcePlay();
  //   }
  // }
  Future<void> _applyRemotePlayPauseAndSeek(ChannelModel ch) async {
    if (isClosed) return;

    // Pause trước nếu remote pause
    if (!ch.isPlaying) {
      await songPlayerCubit.forcePause();
    }

    final targetMs = _computeTargetPositionMs(ch);
    final localPosMs = songPlayerCubit.state.position.inMilliseconds;
    final delta = (targetMs - localPosMs).abs();

    // Sync gắt hơn để “đúng giây”
    if (delta > 300) {
      if (!isClosed)
        emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
      await songPlayerCubit.forceSeek(Duration(milliseconds: targetMs));
      if (!isClosed) emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
    }

    // Nếu remote play -> play sau khi seek
    if (ch.isPlaying) {
      await songPlayerCubit.forcePlay();
    }
  }



  int _computeTargetPositionMs(ChannelModel ch) {
    final startedAt = ch.startedAt?.toDate();
    if (!ch.isPlaying || startedAt == null) {
      return ch.startPositionMs;
    }

    final elapsed = DateTime.now().difference(startedAt).inMilliseconds;
    final target = ch.startPositionMs + elapsed;
    return target < 0 ? 0 : target;
  }

  // void _startDriftCorrection(ChannelModel ch) {
  //   _driftTimer?.cancel();

  //   if (!ch.isPlaying) return;

  //   _driftTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
  //     final latest = state.channel;
  //     if (latest == null) return;
  //     if (!latest.isPlaying) return;

  //     // only for listeners
  //     if (state.isHost) return;

  //     final targetMs = _computeTargetPositionMs(latest);
  //     final localMs = songPlayerCubit.state.position.inMilliseconds;
  //     final delta = (targetMs - localMs).abs();

  //     if (delta > 900) {
  //       emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
  //       await songPlayerCubit.seek(Duration(milliseconds: targetMs));
  //       emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
  //     }
  //   });
  // }
  // void _startDriftCorrection(ChannelModel ch) {
  //   _driftTimer?.cancel();

  //   // chỉ chạy khi đang play
  //   if (!ch.isPlaying) return;

  //   _driftTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
  //     if (isClosed) return;

  //     final latest = state.channel;
  //     if (latest == null) return;
  //     if (!latest.isPlaying) return;

  //     // ✅ chỉ listener (host không drift)
  //     if (state.isHost) return;

  //     final targetMs = _computeTargetPositionMs(latest);
  //     final localMs = songPlayerCubit.state.position.inMilliseconds;
  //     final delta = (targetMs - localMs).abs();

  //     if (delta > 900) {
  //       if (!isClosed) {
  //         emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
  //       }

  //       await songPlayerCubit.seek(Duration(milliseconds: targetMs));

  //       if (!isClosed) {
  //         emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
  //       }
  //     }
  //   });
  // }
  void _startDriftCorrection() {
    _driftTimer?.cancel();

    _driftTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (isClosed) return;
      if (state.isHost) return;

      final latest = state.channel;
      if (latest == null) return;
      if (!latest.isPlaying) return;

      final targetMs = _computeTargetPositionMs(latest);
      final localMs = songPlayerCubit.state.position.inMilliseconds;
      final delta = (targetMs - localMs).abs();

      if (delta > 900) {
        if (!isClosed)
          emit(state.copyWith(syncStatus: ChannelSyncStatus.resyncing));
        await songPlayerCubit.forceSeek(Duration(milliseconds: targetMs));
        if (!isClosed)
          emit(state.copyWith(syncStatus: ChannelSyncStatus.synced));
      }
    });
  }



  // =============================
  // Host: auto sync when track changes by itself
  // =============================
  void _ensureHostAutoTrackSync() {
    // MVP: poll currentSongId to detect auto-advance
    _driftTimer?.cancel();
    String? lastSongId = songPlayerCubit.currentSong?.id;

    _driftTimer = Timer.periodic(const Duration(milliseconds: 600), (_) async {
      if (!state.isHost) return;
      final ch = state.channel;
      if (ch == null) return;

      final cur = songPlayerCubit.currentSong?.id;
      if (cur == null) return;

      if (cur != lastSongId) {
        lastSongId = cur;

        final idx = songPlayerCubit.currentIndex;
        await service.updatePlayback(
          channelId,
          currentSongId: cur,
          currentIndex: idx,
          isPlaying: songPlayerCubit.state.isPlaying,
          startPositionMs: 0,
          bumpStartedAt: true,
        );

        await _hostCountStreamSnapshot();
      }
    });
  }

  // =============================
  // Stream count snapshot (MVP: host increments directly)
  // =============================
  Future<void> _hostCountStreamSnapshot() async {
    final songId = state.channel?.currentSongId;
    if (songId == null || songId.isEmpty) return;

    final count = state.onlineCount;
    if (count <= 0) return;

    // MVP: increment trực tiếp vào songs + daily stats
    final dateKey = _dateKeyLocal();
    final songRef = db.collection('songs').doc(songId);
    final statRef = db
        .collection('daily_song_stats')
        .doc(dateKey)
        .collection('songs')
        .doc(songId);

    final batch = db.batch();
    batch.update(songRef, {'streamCount': FieldValue.increment(count)});
    batch.set(
      statRef,
      {
        'count': FieldValue.increment(count),
        'updatedAt': FieldValue.serverTimestamp()
      },
      SetOptions(merge: true),
    );
    await batch.commit();
  }

  String _dateKeyLocal() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }


  Future<Map<String, String>> _fetchAlbumCovers(Set<String> albumIds) async {
    if (albumIds.isEmpty) return {};

    const chunkSize = 10;
    final result = <String, String>{};
    final list = albumIds.toList();

    for (int i = 0; i < list.length; i += chunkSize) {
      final chunk = list.sublist(i, (i + chunkSize).clamp(0, list.length));

      final q = await db
          .collection('albums') // ✅ nếu collection bạn tên khác thì đổi
          .where(FieldPath.documentId, whereIn: chunk)
          .get();

      for (final doc in q.docs) {
        final data = doc.data();
        // ✅ đổi đúng field cover của album theo schema bạn
        final cover = (data['coverUrl'] ??
            data['imageUrl'] ??
            data['coverImageUrl'] ??
            '') as String;

        if (cover.isNotEmpty) result[doc.id] = cover;
      }
    }
    return result;
  }

  Future<List<SongEntity>> _fetchSongsByIds(List<String> ids) async {
    if (ids.isEmpty) return [];

    const chunkSize = 10;
    final out = <SongEntity>[];

    for (int i = 0; i < ids.length; i += chunkSize) {
      final chunk = ids.sublist(i, (i + chunkSize).clamp(0, ids.length));

      final q = await db
          .collection('songs')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();

      for (final doc in q.docs) {
        final model = m.SongModel.fromSnapshot(doc);
        out.add(model.toEntity(artistNames: const []));
      }
    }

    final albumIds = <String>{};
    for (final s in out) {
      final needsAlbumCover =
          (s.type == 'album-track') || ((s.imageUrl ?? '').isEmpty);

      if (needsAlbumCover && (s.albumId ?? '').isNotEmpty) {
        albumIds.add(s.albumId!);
      }
    }

    final albumCoverMap = await _fetchAlbumCovers(albumIds);

    // ✅ JOIN artist names
    final artistIds = <String>{};
    for (final s in out) {
      for (final id in (s.artistIds ?? const <String>[])) {
        if (id.isNotEmpty) artistIds.add(id);
      }
    }
    final artistNameMap = await _fetchArtistNames(artistIds);

    final outWithNames = out.map((s) {
      final names = (s.artistIds ?? const <String>[])
          .map((id) => artistNameMap[id])
          .whereType<String>()
          .toList();

    final fromAlbum = (s.albumId != null) ? albumCoverMap[s.albumId!] : null;

    final resolvedAlbumCover = (s.albumCoverUrl ?? '').isNotEmpty
          ? s.albumCoverUrl
          : (fromAlbum ?? '');

    final resolvedImageUrl =
          (s.imageUrl ?? '').isNotEmpty ? s.imageUrl : resolvedAlbumCover;

      return SongEntity(
        id: s.id,
        title: s.title,
        artistIds: s.artistIds,
        artistNames: names,
        albumId: s.albumId,
        type: s.type,
        audioUrl: s.audioUrl,
        imageUrl: resolvedImageUrl,
        duration: s.duration,
        releaseDate: s.releaseDate,
        albumCoverUrl: resolvedAlbumCover,
        price: s.price,
        status: s.status,
        teaserStart: s.teaserStart,
        teaserDuration: s.teaserDuration,
        streamCount: s.streamCount,
      );
    }).toList();

    // giữ đúng thứ tự theo ids
    final map = {for (final s in outWithNames) s.id: s};
    return ids.map((id) => map[id]).whereType<SongEntity>().toList();
  }

  Future<Map<String, String>> _fetchArtistNames(Set<String> ids) async {
    if (ids.isEmpty) return {};

    const chunkSize = 10;
    final result = <String, String>{};
    final list = ids.toList();

    for (int i = 0; i < list.length; i += chunkSize) {
      final chunk = list.sublist(i, (i + chunkSize).clamp(0, list.length));

      final q = await db
          .collection('artists') // ✅ nếu collection bạn tên khác, báo mình
          .where(FieldPath.documentId, whereIn: chunk)
          .get();

      for (final doc in q.docs) {
        final data = doc.data();
        final name =
            (data['name'] ?? data['fullname'] ?? data['title'] ?? '') as String;
        if (name.isNotEmpty) result[doc.id] = name;
      }
    }

    return result;
  }

}
