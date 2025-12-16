import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/constants/app_url.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/presentation/home/bloc/new_albums_cubit.dart';
import 'package:mnect/presentation/home/bloc/new_albums_state.dart';
import 'package:mnect/presentation/home/widget/album_detail.dart';

class NewAlbumsSection extends StatelessWidget {
  const NewAlbumsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return BlocProvider(
      create: (_) => NewAlbumsCubit()..startWatching(),
      child: BlocBuilder<NewAlbumsCubit, NewAlbumsState>(
        builder: (context, state) {
          if (state is NewAlbumsLoading) {
            return const SizedBox.shrink();
          }

          if (state is NewAlbumsFailure) {
            // lỗi -> ẩn luôn block, sau này bạn muốn show message cũng được
            return const SizedBox.shrink();
          }

          if (state is NewAlbumsLoaded) {
            final albums = state.albums;
            if (albums.isEmpty) {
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
                          'New albums',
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
                      itemCount: albums.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, index) {
                        final album = albums[index];
                        return _AlbumCard(album: album);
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

class _AlbumCard extends StatelessWidget {
  final AlbumEntity album;
  const _AlbumCard({required this.album});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => AlbumDetailPage(album: album),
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
                child: album.coverUrl != null
                    ? Image.network(
                        album.coverUrl!,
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
              album.title,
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
              album.mainArtistName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isDark? Colors.grey.shade400:Colors.black54,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
