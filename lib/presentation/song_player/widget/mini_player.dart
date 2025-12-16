import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_state.dart';
import 'package:mnect/presentation/song_player/pages/song_player.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return BlocBuilder<SongPlayerCubit, SongPlayerState>(
      builder: (context, state) {
        final cubit = context.read<SongPlayerCubit>();
        final song = cubit.currentSong;

        // nếu chưa có bài nào đang play → ẩn mini-player
        if (song == null) return const SizedBox.shrink();

        final int fallbackSeconds = song.duration ?? 0;
        final Duration totalFromState = state.duration;
        final Duration total = totalFromState.inSeconds > 0
            ? totalFromState
            : Duration(seconds: fallbackSeconds);

        final Duration position = state.position;

        double progress = 0;
        if (total.inMilliseconds > 0) {
          progress = position.inMilliseconds / total.inMilliseconds;
        }

        return GestureDetector(
          onTap: () {
            // Mở full player khi bấm vào mini-player
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => SongPlayerPage(
                  song: song, // vẫn truyền để avoid sửa constructor
                  albumCoverUrl: song.albumCoverUrl,
                ),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color:isDark?  Color(0xFF181818):Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            margin: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // progress bar mỏng ở trên
                LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  minHeight: 2,
                  backgroundColor:isDark? Colors.white10:Colors.black38,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColor.primary),
                ),
                const SizedBox(height: 8),

                // nội dung chính
                Row(
                  children: [
                    // thumbnail
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: Image.network(
                          song.albumCoverUrl?.isNotEmpty == true
                              ? song.albumCoverUrl!
                              : song.imageUrl ?? "",
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(color: Colors.grey[800]),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),

                    // title + artist
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:  TextStyle(
                              color:isDark? Colors.white:Colors.black,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            (song.artistNames != null &&
                                    song.artistNames!.isNotEmpty)
                                ? song.artistNames!.join(', ')
                                : 'Unknown artist',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color:isDark? Colors.grey.shade400:Colors.black87,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 8),

                    // play/pause
                    IconButton(
                      icon: Icon(
                        state.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color:isDark? Colors.white:Colors.black,
                        size: 26,
                      ),
                      onPressed: () => cubit.togglePlayPause(),
                    ),

                    // next
                    IconButton(
                      icon: Icon(
                        Icons.skip_next_rounded,
                        color: cubit.hasNext ? isDark? Colors.white : Colors.black : Colors.grey,
                        size: 24,
                      ),
                      onPressed: cubit.hasNext ? () => cubit.playNext() : null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
