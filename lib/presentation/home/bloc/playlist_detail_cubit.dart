// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:mnect/domain/usecases/playlists/get_playlist_songs.dart';
// import 'playlist_detail_state.dart';

// class PlaylistDetailCubit extends Cubit<PlaylistDetailState> {
//   final GetPlaylistSongsUsecase getPlaylistSongsUsecase;

//   PlaylistDetailCubit(this.getPlaylistSongsUsecase)
//       : super(PlaylistDetailInitial());

//   Future<void> load(String playlistId) async {
//     emit(PlaylistDetailLoading());
//     final result = await getPlaylistSongsUsecase(playlistId);

//     result.fold(
//       (l) => emit(PlaylistDetailError(l.toString())),
//       (r) => emit(PlaylistDetailLoaded(List.from(r))),
//     );
//   }
// }
// import 'dart:async';

// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:mnect/data/models/playlists/playlist.dart';
// import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
// import 'package:mnect/domain/entities/playlists/playlists.dart';
// import 'package:mnect/domain/entities/song/song.dart';
// import 'package:mnect/presentation/home/bloc/playlist_detail_state.dart';
// import 'package:mnect/service_locator.dart';

// class PlaylistDetailCubit extends Cubit<PlaylistDetailState> {
//   PlaylistDetailCubit() : super(PlaylistDetailLoading());

//   StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _playlistSub;

//   /// Giữ lại nếu chỗ khác cần load 1 lần (không realtime)
//   Future<void> load(String playlistId) async {
//     emit(PlaylistDetailLoading());

//     try {
//       final firestore = FirebaseFirestore.instance;

//       // 1. playlist doc
//       final snap =
//           await firestore.collection('playlists').doc(playlistId).get();
//       if (!snap.exists) {
//         emit(PlaylistDetailNotFound());
//         return;
//       }

//       final playlistModel =
//           PlaylistModel.fromFirestore(snap); // bạn đã có model này
//       final playlistEntity = playlistModel.toEntity();

//       // 2. songs
//       final result =
//           await sl<PlaylistsFirebaseService>().getPlaylistSongs(playlistId);

//       result.fold(
//         (err) => emit(PlaylistDetailFailure(message: err.toString())),
//         (data) {
//           final songs = data as List<SongEntity>;
//           emit(
//             PlaylistDetailLoaded(
//               playlist: playlistEntity,
//               songs: songs,
//             ),
//           );
//         },
//       );
//     } catch (e) {
//       emit(PlaylistDetailFailure(message: e.toString()));
//     }
//   }

//   /// 🔁 NEW: Realtime – nghe playlist doc, mỗi lần đổi thì reload songs
//   void startWatching(String playlistId) {
//     _playlistSub?.cancel();
//     emit(PlaylistDetailLoading());

//     final firestore = FirebaseFirestore.instance;

//     _playlistSub =
//         firestore.collection('playlists').doc(playlistId).snapshots().listen(
//       (snap) async {
//         if (!snap.exists) {
//           emit(PlaylistDetailNotFound());
//           return;
//         }

//         try {
//           // 1. Map playlist doc → PlaylistEntity
//           final playlistModel = PlaylistModel.fromFirestore(snap);
//           final playlistEntity = playlistModel.toEntity();

//           // 2. Gọi lại getPlaylistSongs để lấy danh sách bài hát mới nhất
//           final result =
//               await sl<PlaylistsFirebaseService>().getPlaylistSongs(playlistId);

//           result.fold(
//             (err) {
//               emit(PlaylistDetailFailure(message: err.toString()));
//             },
//             (data) {
//               final songs = data as List<SongEntity>;
//               emit(
//                 PlaylistDetailLoaded(
//                   playlist: playlistEntity,
//                   songs: songs,
//                 ),
//               );
//             },
//           );
//         } catch (e) {
//           emit(PlaylistDetailFailure(message: e.toString()));
//         }
//       },
//       onError: (e) {
//         emit(PlaylistDetailFailure(message: e.toString()));
//       },
//     );
//   }

//   @override
//   Future<void> close() {
//     _playlistSub?.cancel();
//     return super.close();
//   }
// }
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/data/models/playlists/playlist.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/bloc/playlist_detail_state.dart';
import 'package:mnect/service_locator.dart';

class PlaylistDetailCubit extends Cubit<PlaylistDetailState> {
  PlaylistDetailCubit() : super(PlaylistDetailLoading());

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _playlistSub;
  int _watchToken = 0; // chống race

  void _safeEmit(PlaylistDetailState s) {
    if (isClosed) return;
    emit(s);
  }

  Future<void> load(String playlistId) async {
    _safeEmit(PlaylistDetailLoading());
    if (playlistId == 'tdth') {
      await sl<PlaylistsFirebaseService>()
          .refreshTodayTopHitIfNeeded(limit: 30);
    }

    try {
      final firestore = FirebaseFirestore.instance;

      final snap =
          await firestore.collection('playlists').doc(playlistId).get();
      if (!snap.exists) {
        _safeEmit(PlaylistDetailNotFound());
        return;
      }

      final playlistEntity = PlaylistModel.fromFirestore(snap).toEntity();

      final result =
          await sl<PlaylistsFirebaseService>().getPlaylistSongs(playlistId);

      result.fold(
        (err) => _safeEmit(PlaylistDetailFailure(message: err.toString())),
        (data) {
          final songs = data as List<SongEntity>;
          _safeEmit(
              PlaylistDetailLoaded(playlist: playlistEntity, songs: songs));
        },
      );
    } catch (e) {
      _safeEmit(PlaylistDetailFailure(message: e.toString()));
    }
  }

  void startWatching(String playlistId) {
    _watchToken++;
    final int token = _watchToken;

    _playlistSub?.cancel();
    _safeEmit(PlaylistDetailLoading());

    final firestore = FirebaseFirestore.instance;

    _playlistSub =
        firestore.collection('playlists').doc(playlistId).snapshots().listen(
      (snap) async {
        // nếu cubit đã close hoặc đã startWatching cái khác -> bỏ
        if (isClosed || token != _watchToken) return;

        if (!snap.exists) {
          _safeEmit(PlaylistDetailNotFound());
          return;
        }

        try {
          final playlistEntity = PlaylistModel.fromFirestore(snap).toEntity();

          final result =
              await sl<PlaylistsFirebaseService>().getPlaylistSongs(playlistId);

          // request về sau khi token đổi/close -> bỏ
          if (isClosed || token != _watchToken) return;

          result.fold(
            (err) => _safeEmit(PlaylistDetailFailure(message: err.toString())),
            (data) {
              final songs = data as List<SongEntity>;
              _safeEmit(
                PlaylistDetailLoaded(playlist: playlistEntity, songs: songs),
              );
            },
          );
        } catch (e) {
          _safeEmit(PlaylistDetailFailure(message: e.toString()));
        }
      },
      onError: (e) {
        _safeEmit(PlaylistDetailFailure(message: e.toString()));
      },
    );
  }

  @override
  Future<void> close() async {
    _watchToken++; // invalidate mọi callback async đang pending
    await _playlistSub?.cancel();
    return super.close();
  }
}
