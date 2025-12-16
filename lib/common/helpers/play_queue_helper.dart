import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';

/// Hàm dùng chung để phát một queue bất kỳ
Future<void> playQueueFromPage({
  required BuildContext context,
  required List<SongEntity> queue,
  int initialIndex = 0,
  bool enableRadio = true,
  String emptyMessage = 'Không có bài hát để phát.',
}) async {
  if (queue.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(emptyMessage)),
    );
    return;
  }

  final player = context.read<SongPlayerCubit>();

  await player.setQueueAndPlay(
    queue: queue,
    initialIndex: initialIndex,
    isRadio: enableRadio,
  );
}
