import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/usecases/search/search_all_usecase.dart';
import 'package:mnect/presentation/search/bloc/search_state.dart';
import 'package:mnect/presentation/search/page/search_page.dart';

class SearchCubit extends Cubit<SearchState> {
  final SearchAllUseCase _searchAllUseCase;
  Timer? _debounce;

  SearchCubit(this._searchAllUseCase) : super(SearchState.initial());

  void onQueryChanged(String value) {
    final trimmed = value.trim();
    emit(state.copyWith(query: trimmed, errorMessage: null));

    _debounce?.cancel();

    if (trimmed.isEmpty) {
      emit(state.copyWith(
        isLoading: false,
        results: [],
        errorMessage: null,
      ));
      return;
    }

    _debounce = Timer(const Duration(milliseconds: 350), () {
      _performSearch(trimmed);
    });
  }

  Future<void> _performSearch(String query) async {
    emit(state.copyWith(isLoading: true, errorMessage: null));

    try {
      final result = await _searchAllUseCase(query);

      final items = <SearchItemViewModel>[];

      // artists
      items.addAll(result.artists.map((a) => SearchItemViewModel(
            id: a.id,
            type: SearchItemType.artist,
            title: a.name,
            imageUrl: a.avatarUrl,
            subtitle: 'Artist',
          )));

      // albums
      items.addAll(result.albums.map((al) => SearchItemViewModel(
            id: al.id,
            type: SearchItemType.album,
            title: al.title,
            imageUrl: al.coverUrl,
            subtitle: 'Album',
          )));

      // songs
      // items.addAll(result.songs.map((s) => SearchItemViewModel(
      //       id: s.id,
      //       type: SearchItemType.song,
      //       title: s.title,
      //       imageUrl: s.coverUrl,
      //       subtitle: 'Song',
      //     )));
      items.addAll(result.songs.map((s) => SearchItemViewModel(
            id: s.id,
            type: SearchItemType.song,
            title: s.title,
            imageUrl: s.coverUrl,
            subtitle: 'Song',
            song: s, // 👈 giữ luôn entity để dùng cho queue
          )));

      // playlists (public: system + user)
      items.addAll(result.playlists.map((p) => SearchItemViewModel(
            id: p.id,
            type: SearchItemType.playlist,
            title: p.title,
            imageUrl: p.coverUrl,
            subtitle: 'Playlist',
          )));

      final q = query.trim().toLowerCase();

      int _textScore(String titleLower) {
        if (titleLower.startsWith(q)) return 0;

        final index = titleLower.indexOf(q);
        if (index == -1) return 3;

        // có khoảng trắng trước => đầu của 1 từ
        if (index > 0 && titleLower[index - 1] == ' ') return 1;

        // nằm giữa từ
        return 2;
      }

      int _typeRank(SearchItemType type) {
        switch (type) {
          case SearchItemType.artist:
            return 0;
          case SearchItemType.playlist:
            return 1;
          case SearchItemType.album:
            return 2;
          case SearchItemType.song:
            return 3;
        }
      }

      items.sort((a, b) {
        final at = a.title.toLowerCase();
        final bt = b.title.toLowerCase();

        final sa = _textScore(at);
        final sb = _textScore(bt);

        if (sa != sb) return sa - sb;

        // tie-break theo loại: artist → playlist → album → song
        final ta = _typeRank(a.type);
        final tb = _typeRank(b.type);
        if (ta != tb) return ta - tb;

        // cuối cùng: sort alphabet
        return at.compareTo(bt);
      });

      emit(state.copyWith(
        isLoading: false,
        results: items,
        errorMessage: null,
      ));
    } catch (e, st) {
      debugPrint('SearchCubit._performSearch error: $e\n$st');
      emit(state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      ));
    }
  }

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }
}
