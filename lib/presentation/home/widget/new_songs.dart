import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/constants/app_url.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/bloc/new_songs_cubit.dart';
import 'package:mnect/presentation/home/bloc/new_songs_state.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/pages/song_player.dart';

class NewSongsSection extends StatelessWidget {
  const NewSongsSection({super.key});

  @override
  Widget build(BuildContext context) {
        final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return BlocProvider(
      create: (_) => NewSongsCubit()..getNewSongs(),
      child: BlocBuilder<NewSongsCubit, NewSongsState>(
        builder: (context, state) {
          if (state is NewSongsLoading) {
            return const SizedBox.shrink();
          }

          if (state is NewSongLoadFailure) {
            // lỗi -> ẩn luôn block, sau này bạn muốn show message cũng được
            return const SizedBox.shrink();
          }

          if (state is NewSongsLoaded) {
            final songs = state.songs;
            if (songs.isEmpty) {
              return const SizedBox.shrink();
            }

            return SizedBox(
              height: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'New songs',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                            color:isDark? Colors.white:Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Horizontal list album
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: songs.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final song = songs[index];
                        return _SongCard(
                          song: song,
                          onTap: () {
                            final player = context.read<SongPlayerCubit>();
                            player.setQueueAndPlay(
                                queue: songs, initialIndex: index);
                            Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute(
                                builder: (_)=> SongPlayerPage(song: song, albumCoverUrl: song.coverUrl,),
                                
                                  ),


                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          }

          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _SongCard extends StatelessWidget {
  final SongEntity song;
  final VoidCallback onTap;
  const _SongCard({required this.onTap, required this.song});

  @override
  Widget build(BuildContext context) {
        final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 120,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // cover
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 1,
                child: song.imageUrl != null
                    ? Image.network(
                        song.imageUrl!,
                        fit: BoxFit.cover,
                      )
                    : Icon(
                        Icons.music_note,
                        color: Colors.white,
                      ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              song.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:isDark? Colors.white:Colors.black,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              song.mainArtistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color:isDark? Colors.grey.shade400:Colors.black54,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
