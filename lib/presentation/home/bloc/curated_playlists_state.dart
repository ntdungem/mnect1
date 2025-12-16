import 'package:mnect/domain/entities/playlists/playlists.dart';

abstract class CuratedPlaylistsState {}

class CuratedPlaylistsLoading extends CuratedPlaylistsState {}

class CuratedPlaylistsLoaded extends CuratedPlaylistsState {
  final List<PlaylistEntity> playlists;

  CuratedPlaylistsLoaded({required this.playlists});
}

class CuratedPlaylistsFailure extends CuratedPlaylistsState {}
