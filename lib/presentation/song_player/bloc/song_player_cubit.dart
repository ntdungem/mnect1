import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/domain/usecases/radio_queue/build_radio_queue.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_state.dart';

class SongPlayerCubit extends Cubit<SongPlayerState> {
  final AudioPlayer _audioPlayer;
  final BuildRadioQueueUseCase _buildRadioQueueUseCase;

  /// Hàng đợi logic của app
  List<SongEntity> _queue = [];
  int _currentIndex = 0;

  /// Playlist thực tế trong AudioPlayer
  ConcatenatingAudioSource? _playlistSource;

  static const Duration _streamThreshold = Duration(seconds: 30);
  bool _hasCountedCurrentPlay = false;

  // Radio flags
  bool _isRadioSession = false;
  bool _isRefilling = false;
  static const int _radioRefillThreshold = 3;

  bool _remoteControlled = false;
  bool _remoteAllowLocalControl = true; // host=true, listener=false

  void setRemoteControlled(
      {required bool enabled, required bool allowLocalControl}) {
    _remoteControlled = enabled;
    _remoteAllowLocalControl = allowLocalControl;
  }


  StreamSubscription<Duration?>? _durSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<PlayerState>? _playerStateSub;
  StreamSubscription<ProcessingState>? _processingSub;
  StreamSubscription<int?>? _indexSub;

  bool _enableLocalStreamCount = true;

  /// Khi join channel => set false để tránh mỗi user tự +1 streamCount.
  /// Khi leave channel => set true lại.
  void setLocalStreamCountEnabled(bool enabled) {
    _enableLocalStreamCount = enabled;
  }


  SongPlayerCubit(
    this._buildRadioQueueUseCase,
    this._audioPlayer,
  ) : super(SongPlayerState.initial()) {
    // Lắng nghe duration
    _durSub = _audioPlayer.durationStream.listen((duration) {
      if (duration != null) {
        emit(state.copyWith(duration: duration));
      }
    });

    // Lắng nghe vị trí hiện tại
    _posSub = _audioPlayer.positionStream.listen((position) {
      emit(state.copyWith(position: position));
      if (!_audioPlayer.playing) return; // ✅ chỉ đếm khi đang phát
      if (!_enableLocalStreamCount) return; // ✅ NEW: tắt đếm khi ở Channel
      if (!_hasCountedCurrentPlay &&
          position >= _streamThreshold &&
          currentSong != null) {
        _hasCountedCurrentPlay = true;
        _incrementStreamCountForCurrentSong();
      }
    });

    // Lắng nghe trạng thái play/pause
    _playerStateSub = _audioPlayer.playerStateStream.listen((playerState) {
      emit(state.copyWith(isPlaying: playerState.playing));
    });

    // Lắng nghe khi playlist phát xong
    _processingSub =
        _audioPlayer.processingStateStream.listen((processingState) {
      if (processingState == ProcessingState.completed) {
        emit(state.copyWith(isPlaying: false));
      }
    });
    _indexSub = _audioPlayer.currentIndexStream.distinct().listen((index) {
      if (index == null) return;
      if (index < 0 || index >= _queue.length) return;

      // ✅ chỉ xử lý khi index thật sự đổi
      if (index == _currentIndex) return;

      _currentIndex = index;
      _hasCountedCurrentPlay = false; // bài mới -> reset đếm stream
      _syncNowPlaying();

      _maybeRefillRadioQueue();
    });
  }

  // ====== Queue info ======
  List<SongEntity> get queue => _queue;
  int get currentIndex => _currentIndex;
  bool get hasQueue => _queue.isNotEmpty;

  SongEntity? get currentSong => hasQueue ? _queue[_currentIndex] : null;

  bool get hasNext => hasQueue && _currentIndex < _queue.length - 1;
  bool get hasPrevious => hasQueue && _currentIndex > 0;

  void _syncNowPlaying({bool queueChanged = false}) {
    emit(
      state.copyWith(
        currentSong: currentSong,
        currentIndex: _currentIndex,
        queueLength: _queue.length,
        queueVersion:
            queueChanged ? state.queueVersion + 1 : state.queueVersion,
      ),
    );
  }

  String _dateKeyLocal() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }


  /// Helper: build AudioSource có MediaItem từ SongEntity
  AudioSource _buildAudioSourceFromSong(SongEntity song) {
    final url = song.audioUrl ?? '';
    final coverUrl = song.coverUrl;

    final mediaItem = MediaItem(
      id: song.id,
      title: song.title,
      artist: (song.artistNames != null && song.artistNames!.isNotEmpty)
          ? song.artistNames!.join(', ')
          : '',
      artUri: (coverUrl != null && coverUrl.isNotEmpty)
          ? Uri.parse(coverUrl)
          : null,
    );

    return AudioSource.uri(
      Uri.parse(url),
      tag: mediaItem,
    );
  }

  // ====== Set queue từ bất kỳ màn hình nào ======
  // Future<void> setQueueAndPlay({
  //   required List<SongEntity> queue,
  //   required int initialIndex,
  //   bool isRadio = false,
  //   bool autoPlay = true,
  // }) async {
  //   if (queue.isEmpty) return;

  //   // Lọc bớt bài không có url
  //   final validQueue =
  //       queue.where((s) => (s.audioUrl ?? '').isNotEmpty).toList();
  //   if (validQueue.isEmpty) {
  //     emit(state.copyWith(
  //       hasError: true,
  //       isLoading: false,
  //       isPlaying: false,
  //     ));
  //     return;
  //   }

  //   _queue = validQueue;
  //   _currentIndex = initialIndex.clamp(0, _queue.length - 1);
  //   _isRadioSession = isRadio;
  //   _hasCountedCurrentPlay = false;

  //   if (!autoPlay) {
  //     await _audioPlayer
  //         .pause(); // ✅ đảm bảo không tiếp tục phát khi đổi source
  //   }

  //   // Build playlist cho AudioPlayer
  //   final sources = _queue.map(_buildAudioSourceFromSong).toList();
  //   _playlistSource = ConcatenatingAudioSource(children: sources);

  //   emit(
  //     state.copyWith(
  //       isLoading: true,
  //       hasError: false,
  //       position: Duration.zero,
  //       duration: Duration.zero,
  //       currentSong: currentSong,
  //       currentIndex: _currentIndex,
  //       queueLength: _queue.length,
  //       queueVersion: state.queueVersion + 1,
  //     ),
  //   );

  //   try {
  //     await _audioPlayer.stop();

  //     final duration = await _audioPlayer.setAudioSource(
  //       _playlistSource!,
  //       initialIndex: _currentIndex,
  //       initialPosition: Duration.zero,
  //     );

  //     await _audioPlayer.play();

  //     emit(
  //       state.copyWith(
  //         isLoading: false,
  //         isPlaying: true,
  //         duration: duration ?? Duration.zero,
  //         position: Duration.zero,
  //       ),
  //     );
  //   } catch (e) {
  //     emit(
  //       state.copyWith(
  //         isLoading: false,
  //         hasError: true,
  //         isPlaying: false,
  //       ),
  //     );
  //   }
  //   final duration = await _audioPlayer.setAudioSource(
  //     _playlistSource!,
  //     initialIndex: _currentIndex,
  //     initialPosition: Duration.zero,
  //   );

  //   if (autoPlay) {
  //     await _audioPlayer.play();
  //   }

  //   emit(state.copyWith(
  //     isLoading: false,
  //     isPlaying: autoPlay,
  //     duration: duration ?? Duration.zero,
  //     position: Duration.zero,
  //   ));
  // }
  // Future<void> setQueueAndPlay({
  //   required List<SongEntity> queue,
  //   required int initialIndex,
  //   bool isRadio = false,
  //   bool autoPlay = true,
  // }) async {
  //   if (queue.isEmpty) return;

  //   // Lọc bớt bài không có url
  //   final validQueue =
  //       queue.where((s) => (s.audioUrl ?? '').isNotEmpty).toList();
  //   if (validQueue.isEmpty) {
  //     emit(state.copyWith(
  //       hasError: true,
  //       isLoading: false,
  //       isPlaying: false,
  //     ));
  //     return;
  //   }

  //   _queue = validQueue;
  //   _currentIndex = initialIndex.clamp(0, _queue.length - 1);
  //   _isRadioSession = isRadio;
  //   _hasCountedCurrentPlay = false;

  //   // Build playlist cho AudioPlayer
  //   final sources = _queue.map(_buildAudioSourceFromSong).toList();
  //   _playlistSource = ConcatenatingAudioSource(children: sources);

  //   emit(
  //     state.copyWith(
  //       isLoading: true,
  //       hasError: false,
  //       position: Duration.zero,
  //       duration: Duration.zero,
  //       currentSong: currentSong,
  //       currentIndex: _currentIndex,
  //       queueLength: _queue.length,
  //       queueVersion: state.queueVersion + 1,
  //       // isPlaying sẽ set sau
  //     ),
  //   );

  //   try {
  //     // ✅ đảm bảo dừng hẳn trước khi đổi source (tránh tiếp tục phát)
  //     await _audioPlayer.stop();

  //     final duration = await _audioPlayer.setAudioSource(
  //       _playlistSource!,
  //       initialIndex: _currentIndex,
  //       initialPosition: Duration.zero,
  //     );

  //     if (autoPlay) {
  //       await _audioPlayer.play();
  //     } else {
  //       // giữ chắc chắn pause
  //       await _audioPlayer.pause();
  //     }

  //     emit(
  //       state.copyWith(
  //         isLoading: false,
  //         isPlaying: autoPlay,
  //         duration: duration ?? Duration.zero,
  //         position: Duration.zero,
  //       ),
  //     );
  //   } catch (e) {
  //     emit(
  //       state.copyWith(
  //         isLoading: false,
  //         hasError: true,
  //         isPlaying: false,
  //       ),
  //     );
  //   }
  // }
  // Future<void> setQueueAndPlay({
  //   required List<SongEntity> queue,
  //   required int initialIndex,
  //   bool isRadio = false,
  //   bool autoPlay = true,
  // }) async {
  //   if (queue.isEmpty) return;

  //   final validQueue =
  //       queue.where((s) => (s.audioUrl ?? '').isNotEmpty).toList();
  //   if (validQueue.isEmpty) {
  //     emit(state.copyWith(
  //       hasError: true,
  //       isLoading: false,
  //       isPlaying: false,
  //     ));
  //     return;
  //   }

  //   _queue = validQueue;
  //   _currentIndex = initialIndex.clamp(0, _queue.length - 1);
  //   _isRadioSession = isRadio;
  //   _hasCountedCurrentPlay = false;

  //   final sources = _queue.map(_buildAudioSourceFromSong).toList();
  //   _playlistSource = ConcatenatingAudioSource(children: sources);

  //   emit(state.copyWith(
  //     isLoading: true,
  //     hasError: false,
  //     position: Duration.zero,
  //     duration: Duration.zero,
  //     currentSong: currentSong,
  //     currentIndex: _currentIndex,
  //     queueLength: _queue.length,
  //     queueVersion: state.queueVersion + 1,
  //   ));

  //   try {
  //     // ✅ stop trước khi đổi source để tránh tự phát tiếp
  //     await _audioPlayer.stop();

  //     final duration = await _audioPlayer.setAudioSource(
  //       _playlistSource!,
  //       initialIndex: _currentIndex,
  //       initialPosition: Duration.zero,
  //     );

  //     if (autoPlay) {
  //       await _audioPlayer.play();
  //     } else {
  //       await _audioPlayer.pause();
  //     }

  //     emit(state.copyWith(
  //       isLoading: false,
  //       isPlaying: autoPlay,
  //       duration: duration ?? Duration.zero,
  //       position: Duration.zero,
  //     ));
  //   } catch (_) {
  //     emit(state.copyWith(
  //       isLoading: false,
  //       hasError: true,
  //       isPlaying: false,
  //     ));
  //   }
  // }
  Future<void> setQueueAndPlay({
    required List<SongEntity> queue,
    required int initialIndex,
    bool isRadio = false,
    bool autoPlay = true,
  }) async {
    if (queue.isEmpty) return;

    final validQueue =
        queue.where((s) => (s.audioUrl ?? '').isNotEmpty).toList();
    if (validQueue.isEmpty) {
      emit(state.copyWith(
        hasError: true,
        isLoading: false,
        isPlaying: false,
      ));
      return;
    }

    _queue = validQueue;
    _currentIndex = initialIndex.clamp(0, _queue.length - 1);
    _isRadioSession = isRadio;
    _hasCountedCurrentPlay = false;

    final sources = _queue.map(_buildAudioSourceFromSong).toList();
    _playlistSource = ConcatenatingAudioSource(children: sources);

    emit(state.copyWith(
      isLoading: true,
      hasError: false,
      position: Duration.zero,
      duration: Duration.zero,
      currentSong: currentSong,
      currentIndex: _currentIndex,
      queueLength: _queue.length,
      queueVersion: state.queueVersion + 1,
    ));

    try {
      await _audioPlayer.stop();

      final duration = await _audioPlayer.setAudioSource(
        _playlistSource!,
        initialIndex: _currentIndex,
        initialPosition: Duration.zero,
      );

      if (autoPlay) {
        await _audioPlayer.play();
      } else {
        await _audioPlayer.pause();
      }

      emit(state.copyWith(
        isLoading: false,
        isPlaying: autoPlay,
        duration: duration ?? Duration.zero,
        position: Duration.zero,
      ));
    } catch (_) {
      emit(state.copyWith(
        isLoading: false,
        hasError: true,
        isPlaying: false,
      ));
    }
  }




  /// Chèn 1 bài vào ngay sau bài hiện tại (KHÔNG reset queue)
  Future<void> insertNext(
    SongEntity song, {
    bool dedupe = true,
  }) async {
    final url = song.audioUrl ?? '';
    if (url.isEmpty) return;

    // Nếu chưa có queue thì play luôn bài này
    if (!hasQueue) {
      await setQueueAndPlay(
        queue: [song],
        initialIndex: 0,
        isRadio: false,
      );
      return;
    }

    // Chèn chính bài đang phát -> bỏ qua
    if (currentSong?.id == song.id) return;

    // Remove trùng nếu cần
    if (dedupe) {
      final existingIndex = _queue.indexWhere((s) => s.id == song.id);
      if (existingIndex != -1) {
        _queue.removeAt(existingIndex);
        if (_playlistSource != null) {
          await _playlistSource!.removeAt(existingIndex);
        }

        if (existingIndex <= _currentIndex) {
          _currentIndex = (_currentIndex - 1).clamp(0, _queue.length - 1);
        }
      }
    }

    final insertIndex = (_currentIndex + 1).clamp(0, _queue.length);
    _queue.insert(insertIndex, song);
    if (_playlistSource != null) {
      await _playlistSource!.insert(
        insertIndex,
        _buildAudioSourceFromSong(song),
      );
    }

    _syncNowPlaying(queueChanged: true);
  }

  /// (tuỳ chọn) Chèn nhiều bài liên tiếp sau bài hiện tại
  Future<void> insertNextMany(
    List<SongEntity> songs, {
    bool dedupe = true,
  }) async {
    if (songs.isEmpty) return;

    int offset = 1;
    for (final s in songs) {
      await _insertNextInternal(s, dedupe: dedupe, offset: offset);
      offset++;
    }
    _syncNowPlaying(queueChanged: true);
  }

  Future<void> _insertNextInternal(
    SongEntity song, {
    required bool dedupe,
    required int offset,
  }) async {
    final url = song.audioUrl ?? '';
    if (url.isEmpty) return;

    if (!hasQueue) {
      await setQueueAndPlay(queue: [song], initialIndex: 0, isRadio: false);
      return;
    }
    if (currentSong?.id == song.id) return;

    if (dedupe) {
      final existingIndex = _queue.indexWhere((s) => s.id == song.id);
      if (existingIndex != -1) {
        _queue.removeAt(existingIndex);
        if (_playlistSource != null) {
          await _playlistSource!.removeAt(existingIndex);
        }
        if (existingIndex <= _currentIndex) {
          _currentIndex = (_currentIndex - 1).clamp(0, _queue.length - 1);
        }
      }
    }

    final insertIndex = (_currentIndex + offset).clamp(0, _queue.length);
    _queue.insert(insertIndex, song);
    if (_playlistSource != null) {
      await _playlistSource!.insert(
        insertIndex,
        _buildAudioSourceFromSong(song),
      );
    }
  }

  /// Radio: play từ 1 bài seed (Search / single)
  Future<void> playRadioFromSong(SongEntity seed) async {
    final radioQueue = await _buildRadioQueueUseCase(seed, limit: 30);
    if (radioQueue.isEmpty) return;

    await setQueueAndPlay(
      queue: radioQueue,
      initialIndex: 0,
      isRadio: true,
    );
  }

  Future<void> _incrementStreamCountForCurrentSong() async {
    final song = currentSong;
    if (song == null) return;

    try {
      final db = FirebaseFirestore.instance;
      final dateKey = _dateKeyLocal();

      final songRef = db.collection('songs').doc(song.id);
      final statRef = db
          .collection('daily_song_stats')
          .doc(dateKey)
          .collection('songs')
          .doc(song.id);

      final batch = db.batch();

      batch.update(songRef, {'streamCount': FieldValue.increment(1)});

      batch.set(
        statRef,
        {
          'count': FieldValue.increment(1),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      await batch.commit();
    } catch (_) {}
  }


  // 🔥 Auto-refill radio queue khi gần hết
  Future<void> _maybeRefillRadioQueue() async {
    if (!_isRadioSession) return;
    if (_isRefilling) return;
    if (!hasQueue) return;

    final remaining = _queue.length - 1 - _currentIndex;
    if (remaining > _radioRefillThreshold) return;

    _isRefilling = true;
    try {
      // seed mới cho radio: bài cuối queue hiện tại
      final seed = _queue.last;

      var newRadio = await _buildRadioQueueUseCase(seed, limit: 20);
      if (newRadio.isEmpty) return;

      // chỉ nhận bài có audioUrl hợp lệ
      newRadio = newRadio.where((s) => (s.audioUrl ?? '').isNotEmpty).toList();
      if (newRadio.isEmpty) return;

      final existingIds = _queue.map((s) => s.id).toSet();
      final toAppend = <SongEntity>[];

      for (final s in newRadio) {
        if (!existingIds.contains(s.id)) {
          toAppend.add(s);
          existingIds.add(s.id);
        }
      }

      if (toAppend.isNotEmpty) {
        _queue.addAll(toAppend);

        if (_playlistSource != null) {
          final newSources = toAppend.map(_buildAudioSourceFromSong).toList();
          await _playlistSource!.addAll(newSources);
        }

        _syncNowPlaying(queueChanged: true);
      }
    } finally {
      _isRefilling = false;
    }
  }

  // ====== Controls ======
  // Future<void> togglePlayPause() async {
  //   if (_remoteControlled && !_remoteAllowLocalControl) return;

  //   if (!hasQueue) return;
  //   if (_audioPlayer.playing) {
  //     await _audioPlayer.pause();
  //   } else {
  //     await _audioPlayer.play();
  //   }
  //   // isPlaying sẽ tự update qua playerStateStream
  // }

  // Future<void> playNext() async {
  //   if (_remoteControlled && !_remoteAllowLocalControl) return;

  //   if (!hasQueue) return;

  //   if (_audioPlayer.hasNext) {
  //     await _audioPlayer.seekToNext();
  //     await _audioPlayer.play();
  //   } else {
  //     // Hết queue (playlist thường, radio không refill được, ...)
  //     await _audioPlayer.stop();
  //     emit(state.copyWith(isPlaying: false));
  //   }
  // }

  // Future<void> playPrevious() async {
  //   if (_remoteControlled && !_remoteAllowLocalControl) return;

  //   if (!hasQueue) return;

  //   if (_audioPlayer.hasPrevious) {
  //     await _audioPlayer.seekToPrevious();
  //     await _audioPlayer.play();
  //   } else {
  //     // Không có bài trước -> tua về đầu bài hiện tại
  //     await _audioPlayer.seek(Duration.zero);
  //   }
  // }

  // Future<void> seek(Duration position) async {
  //   if (_remoteControlled && !_remoteAllowLocalControl) return;

  //   if (!hasQueue) return;
  //   await _audioPlayer.seek(position);
  // }
  Future<void> togglePlayPause() async {
    if (_remoteControlled && !_remoteAllowLocalControl) return; // ✅ listener bị khóa
    if (!hasQueue) return;

    if (_audioPlayer.playing) {
      await _audioPlayer.pause();
      emit(state.copyWith(isPlaying: false));
    } else {
      await _audioPlayer.play();
      emit(state.copyWith(isPlaying: true));
    }
  }

  Future<void> playNext() async {
    if (_remoteControlled && !_remoteAllowLocalControl) return; // ✅ listener bị khóa
    if (!hasQueue) return;

    if (_audioPlayer.hasNext) {
      await _audioPlayer.seekToNext();
      await _audioPlayer.play();
      emit(state.copyWith(isPlaying: true));
    } else {
      await _audioPlayer.stop();
      emit(state.copyWith(isPlaying: false));
    }
  }

  Future<void> playPrevious() async {
    if (_remoteControlled && !_remoteAllowLocalControl) return; // ✅ listener bị khóa
    if (!hasQueue) return;

    if (_audioPlayer.hasPrevious) {
      await _audioPlayer.seekToPrevious();
      await _audioPlayer.play();
      emit(state.copyWith(isPlaying: true));
    } else {
      await _audioPlayer.seek(Duration.zero);
    }
  }

  Future<void> seek(Duration position) async {
    if (_remoteControlled && !_remoteAllowLocalControl) return; // ✅ listener bị khóa
    await _audioPlayer.seek(position);
  }


  Future<void> stop() async {
    await _audioPlayer.stop();
    emit(state.copyWith(isPlaying: false, position: Duration.zero));
  }

  Future<void> play() async {
    await _audioPlayer.play();
    emit(state.copyWith(isPlaying: true));
  }

  Future<void> pause() async {
    await _audioPlayer.pause();
    emit(state.copyWith(isPlaying: false));
  }

  Future<void> forcePlay() async {
    await _audioPlayer.play();
    emit(state.copyWith(isPlaying: true));
  }

  Future<void> forcePause() async {
    await _audioPlayer.pause();
    emit(state.copyWith(isPlaying: false));
  }

  Future<void> forceSeek(Duration position) async {
    await _audioPlayer.seek(position);
  }



  @override
  Future<void> close() async {
    await _durSub?.cancel();
    await _posSub?.cancel();
    await _playerStateSub?.cancel();
    await _processingSub?.cancel();
    await _indexSub?.cancel();
    await _audioPlayer.stop();
    return super.close();
  }
}
