import 'package:dartz/dartz.dart';

abstract class PlaylistsRepository {
  Future<Either> getUserPlaylists();
  Future<Either> getCuratedPlaylists();
  Future<Either> getPlaylistSongs(String playlistId);
  Stream<Either> watchUserPlaylists();

}
