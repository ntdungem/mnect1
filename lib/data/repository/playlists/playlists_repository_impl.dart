import 'package:dartz/dartz.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/repository/playlists/playlists.dart';
import 'package:mnect/service_locator.dart';

class PlaylistsRepositoryImpl extends PlaylistsRepository {
  @override
  Future<Either> getUserPlaylists() async {
    return await sl<PlaylistsFirebaseService>().getUserPlaylists();
  }
  
  @override
  Future<Either> getCuratedPlaylists() async {
    return await sl<PlaylistsFirebaseService>().getCuratedPlaylists();
  }

  @override
  Future<Either> getPlaylistSongs(String playlistId) async {
    return await sl<PlaylistsFirebaseService>().getPlaylistSongs(playlistId);
  }

  @override
  Stream<Either> watchUserPlaylists() {
    return sl<PlaylistsFirebaseService>().watchUserPlaylists();
  }
}
