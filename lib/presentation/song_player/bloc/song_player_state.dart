
import 'package:flutter/foundation.dart';
import 'package:mnect/domain/entities/song/song.dart';

class SongPlayerState {
  final bool isLoading;
  final bool isPlaying;
  final bool hasError;
  final Duration position;
  final Duration duration;

  // ✅ NEW: đồng bộ UI ngay khi đổi queue/bài
  final SongEntity? currentSong;
  final int currentIndex;
  final int queueLength;
  final int queueVersion; // chỉ tăng khi queue thay đổi cấu trúc

  const SongPlayerState({
    required this.isLoading,
    required this.isPlaying,
    required this.hasError,
    required this.position,
    required this.duration,
    required this.currentSong,
    required this.currentIndex,
    required this.queueLength,
    required this.queueVersion,
  });

  factory SongPlayerState.initial() {
    return const SongPlayerState(
      isLoading: false,
      isPlaying: false,
      hasError: false,
      position: Duration.zero,
      duration: Duration.zero,
      currentSong: null,
      currentIndex: 0,
      queueLength: 0,
      queueVersion: 0,
    );
  }

  bool get hasQueue => queueLength > 0;
  bool get hasNext => hasQueue && currentIndex < queueLength - 1;
  bool get hasPrevious => hasQueue && currentIndex > 0;

  SongPlayerState copyWith({
    bool? isLoading,
    bool? isPlaying,
    bool? hasError,
    Duration? position,
    Duration? duration,
    SongEntity? currentSong,
    int? currentIndex,
    int? queueLength,
    int? queueVersion,
  }) {
    return SongPlayerState(
      isLoading: isLoading ?? this.isLoading,
      isPlaying: isPlaying ?? this.isPlaying,
      hasError: hasError ?? this.hasError,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      currentSong: currentSong ?? this.currentSong,
      currentIndex: currentIndex ?? this.currentIndex,
      queueLength: queueLength ?? this.queueLength,
      queueVersion: queueVersion ?? this.queueVersion,
    );
  }
}
