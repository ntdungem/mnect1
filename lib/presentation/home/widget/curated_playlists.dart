import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/constants/app_url.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/presentation/home/bloc/curated_playlists_cubit.dart';
import 'package:mnect/presentation/home/bloc/curated_playlists_state.dart';
import 'package:mnect/presentation/home/widget/playlist_detail.dart';

class CuratedPlaylistsSection extends StatelessWidget {
  const CuratedPlaylistsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return BlocProvider(
      create: (_) => CuratedPlaylistsCubit()..getCuratedPlaylists(),
      child: BlocBuilder<CuratedPlaylistsCubit, CuratedPlaylistsState>(
        builder: (context, state) {
          if (state is CuratedPlaylistsLoading) {
            return const SizedBox.shrink();
          }

          if (state is CuratedPlaylistsFailure) {
            return const SizedBox.shrink();
          }

          if (state is CuratedPlaylistsLoaded) {
            final playlists = state.playlists;
            if (playlists.isEmpty) {
              return const SizedBox.shrink();
            }

            return SizedBox(
              height: 220,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title: "You might like"
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'You might like',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 20,
                            color: isDark? Colors.white:Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Horizontal list
                  Expanded(
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: playlists.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final playlist = playlists[index];
                        return _CuratedPlaylistCard(playlist: playlist);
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

class _CuratedPlaylistCard extends StatelessWidget {
  final PlaylistEntity playlist;
  const _CuratedPlaylistCard({required this.playlist});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PlaylistDetailPage(playlist: playlist),
          ),
        );
      },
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
                child: playlist.coverUrl != null
                    ? Image.network(
                        playlist.coverUrl!,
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
              playlist.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark? Colors.white:Colors.black,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
