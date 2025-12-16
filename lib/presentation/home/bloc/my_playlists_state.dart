import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';

abstract class MyPlaylistsState {}

class MyPlaylistsLoading extends MyPlaylistsState {}

class MyPlaylistsLoaded extends MyPlaylistsState {
  final List<PlaylistEntity> playlists;

  MyPlaylistsLoaded({required this.playlists});
}

class MyPlaylistsEmpty extends MyPlaylistsState {}

class MyPlaylistsFailure extends MyPlaylistsState {}
