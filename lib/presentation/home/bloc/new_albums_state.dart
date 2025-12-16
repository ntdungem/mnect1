import 'package:mnect/domain/entities/album/album.dart';

abstract class NewAlbumsState {}

class NewAlbumsLoading extends NewAlbumsState {}

class NewAlbumsLoaded extends NewAlbumsState {
  final List<AlbumEntity> albums;

  NewAlbumsLoaded({required this.albums});
}

class NewAlbumsFailure extends NewAlbumsState {}
