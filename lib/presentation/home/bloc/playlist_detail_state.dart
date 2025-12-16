
// import 'package:mnect/domain/entities/playlists/playlists.dart';
// import 'package:mnect/domain/entities/song/song.dart';

// abstract class PlaylistDetailState {}

// class PlaylistDetailInitial extends PlaylistDetailState {}

// class PlaylistDetailLoading extends PlaylistDetailState {}

// class PlaylistDetailLoaded extends PlaylistDetailState {
//   final List<SongEntity> songs;
//   final PlaylistEntity playlist;


//   PlaylistDetailLoaded(this.songs, this.playlist);

//   @override
//   List<Object?> get props => [songs];
// }

// class PlaylistDetailError extends PlaylistDetailState {
//   final String message;
//   PlaylistDetailError(this.message);

//   @override
//   List<Object?> get props => [message];
// }
import 'package:equatable/equatable.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';

abstract class PlaylistDetailState extends Equatable {
  const PlaylistDetailState();

  @override
  List<Object?> get props => [];
}

/// Đang load / lần đầu subscribe stream
class PlaylistDetailLoading extends PlaylistDetailState {
  const PlaylistDetailLoading();
}

/// Load thành công
class PlaylistDetailLoaded extends PlaylistDetailState {
  final PlaylistEntity playlist;
  final List<SongEntity> songs;

  const PlaylistDetailLoaded({
    required this.playlist,
    required this.songs,
  });

  @override
  List<Object?> get props => [playlist, songs];
}

/// Playlist không tồn tại (bị xoá, id sai, ...)
class PlaylistDetailNotFound extends PlaylistDetailState {
  const PlaylistDetailNotFound();
}

/// Lỗi chung (Firestore, network, mapping, ...)
class PlaylistDetailFailure extends PlaylistDetailState {
  final String message;

  const PlaylistDetailFailure({required this.message});

  @override
  List<Object?> get props => [message];
}
