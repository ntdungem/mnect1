import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/domain/usecases/albums/get_news_albums.dart';
import 'package:mnect/domain/usecases/albums/watch_new_album.dart';
import 'package:mnect/presentation/home/bloc/new_albums_state.dart';
import 'package:mnect/service_locator.dart';

class NewAlbumsCubit extends Cubit<NewAlbumsState> {
  NewAlbumsCubit() : super(NewAlbumsLoading());
  StreamSubscription? _sub;


  Future<void> getNewAlbums() async {
    final result = await sl<GetNewsAlbumsUsecase>().call();

    result.fold(
      (l) => emit(NewAlbumsFailure()),
      (data) {
        final albums = data as List; // List<AlbumEntity>
        emit(NewAlbumsLoaded(albums: albums.cast()));
      },
    );
  }

  /// 🔁 Realtime "New albums"
  void startWatching() {
    _sub?.cancel();
    emit(NewAlbumsLoading());

    final usecase = sl<WatchNewsAlbumsUsecase>();

    _sub = usecase().listen((either) {
      either.fold(
        (l) => emit(NewAlbumsFailure()),
        (data) {
          final albums = (data as List).cast<AlbumEntity>();
          emit(NewAlbumsLoaded(albums: albums));
        },
      );
    },
    onError: (e, _) {
        if (isClosed) return;
        emit(NewAlbumsFailure()); // ✅ không để error “văng” ra ngoài
      },
    );
  }

   @override
  Future<void> close() async {
    await _sub
        ?.cancel(); // ✅ quan trọng: sign out sẽ dispose cubit -> stream chết
    return super.close();
  }
}
