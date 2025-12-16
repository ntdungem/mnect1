// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:mnect/domain/usecases/playlists/get_user_playlist.dart';
// import 'package:mnect/presentation/home/bloc/my_playlists_state.dart';
// import 'package:mnect/service_locator.dart';

// class MyPlaylistsCubit extends Cubit<MyPlaylistsState> {
//   MyPlaylistsCubit() : super(MyPlaylistsLoading());

//   Future<void> loadMyPlaylists() async {
//     final result = await sl<GetUserPlaylistsUsecase>().call();

//     result.fold(
//       (l) => emit(MyPlaylistsFailure()),
//       (data) {
//         final playlists = data as List; // List<PlaylistEntity>
//         if (playlists.isEmpty) {
//           emit(MyPlaylistsEmpty());
//         } else {
//           emit(MyPlaylistsLoaded(playlists: playlists.cast()));
//         }
//       },
//     );
//   }
// }
import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/usecases/playlists/get_user_playlist.dart';
import 'package:mnect/domain/usecases/playlists/watch_playlist.dart';
import 'package:mnect/presentation/home/bloc/my_playlists_state.dart';
import 'package:mnect/service_locator.dart';

class MyPlaylistsCubit extends Cubit<MyPlaylistsState> {
  MyPlaylistsCubit() : super(MyPlaylistsLoading());

  StreamSubscription? _sub;

  /// Giữ lại nếu có chỗ cần load 1 lần (không realtime)
  Future<void> loadMyPlaylists() async {
    emit(MyPlaylistsLoading());

    final result = await sl<GetUserPlaylistsUsecase>().call();

    result.fold(
      (l) => emit(MyPlaylistsFailure()),
      (data) {
        final playlists = data as List; // List<PlaylistEntity>
        if (playlists.isEmpty) {
          emit(MyPlaylistsEmpty());
        } else {
          emit(MyPlaylistsLoaded(playlists: playlists.cast()));
        }
      },
    );
  }

  /// NEW: realtime – nghe stream từ Firestore qua usecase
  void startWatching() {
    _sub?.cancel();
    emit(MyPlaylistsLoading());

    final usecase = sl<WatchUserPlaylistsUsecase>();

    _sub = usecase().listen((either) {
      either.fold(
        (err) {
          emit(MyPlaylistsFailure());
        },
        (data) {
          final playlists = data as List<PlaylistEntity>;
          if (playlists.isEmpty) {
            emit(MyPlaylistsEmpty());
          } else {
            emit(MyPlaylistsLoaded(playlists: playlists));
          }
        },
      );
    },
    onError: (e, _) {
        if (isClosed) return;
        emit(MyPlaylistsFailure());
      },
    );
  }

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
