
import 'package:mnect/domain/entities/song/song.dart';

abstract class AlbumDetailState{}

class AlbumDetailInitial extends AlbumDetailState {}

class AlbumDetailLoading extends AlbumDetailState {}

class AlbumDetailLoaded extends AlbumDetailState {
  final List<SongEntity> songs;

  AlbumDetailLoaded(this.songs);

  @override
  List<Object?> get props => [songs];
}

class AlbumDetailError extends AlbumDetailState {
  final String message;

  AlbumDetailError(this.message);

  @override
  List<Object?> get props => [message];
}
