import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/domain/entities/artist/artist.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';
// import 'package:mnect/domain/entities/artist.dart'; // file này bạn đã có hoặc tự tạo

class SearchResultEntity {
  final List<ArtistEntity> artists;
  final List<AlbumEntity> albums;
  final List<SongEntity> songs;
  final List<PlaylistEntity> playlists;

  const SearchResultEntity({
    required this.artists,
    required this.albums,
    required this.songs,
    required this.playlists,
  });

  static const empty = SearchResultEntity(
    artists: [],
    albums: [],
    songs: [],
    playlists: [],
  );
}
