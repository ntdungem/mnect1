import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/helpers/play_queue_helper.dart';
import 'package:mnect/common/widgets/bottom_sheet/song_option_sheet.dart';
import 'package:mnect/domain/entities/album/album.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/pages/song_player.dart';
import 'package:palette_generator/palette_generator.dart';

import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/bloc/album_detail_cubit.dart';
import 'package:mnect/presentation/home/bloc/album_detail_state.dart';
import 'package:mnect/service_locator.dart';

class AlbumDetailPage extends StatelessWidget {
  final AlbumEntity? album;
  final String? albumId;

  const AlbumDetailPage({
    super.key,
    this.album,
    this.albumId,
  }) : assert(
          album != null || albumId != null,
          'Phải truyền vào playlist hoặc playlistId',
        );

  Future<AlbumEntity?> _resolveAlbum() async {
    // Nếu đã có playlist từ Home → dùng luôn
    if (album != null) return album;

    // Nếu chỉ có playlistId (từ Search) → query Firestore
    final doc = await FirebaseFirestore.instance
        .collection('albums')
        .doc(albumId!)
        .get();

    if (!doc.exists) return null;

    final data = doc.data()!;

    return AlbumEntity(
      id: doc.id,
      title: data['title'] ?? '',
      coverUrl: data['coverUrl'],
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AlbumEntity?>(
      future: _resolveAlbum(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          // Loading đơn giản
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: Text('Không tìm thấy playlist')),
          );
        }

        final resolvedAlbum = snapshot.data!;

        return BlocProvider(
          create: (_) => AlbumDetailCubit(sl())..load(resolvedAlbum.id),
          child: _AlbumDetailBody(album: resolvedAlbum),
        );
      },
    );
  }
}

class _AlbumDetailBody extends StatelessWidget {
    final AlbumEntity album;
  const _AlbumDetailBody({super.key, required this.album});

  Future<PaletteGenerator?> _generatePalette() async {
    if (album.coverUrl == null || album.coverUrl!.isEmpty) return null;
    try {
      return await PaletteGenerator.fromImageProvider(
        NetworkImage(album.coverUrl!),
        size: const Size(200, 200),
        maximumColorCount: 16,
      );
    } catch (_) {
      return null;
    }
  }
  

  String _formatAlbumMeta(AlbumEntity album) {
    // Format: "Album • 14 thg 2, 2025"
    final releaseDate = album.releaseDate;
    if (releaseDate == null) return 'Album';

    final d = releaseDate;
    return 'Album • ${d.day} thg ${d.month}, ${d.year}';
  }

    @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    return BlocProvider(
      create: (_) => AlbumDetailCubit(sl())..load(album.id),
      child: FutureBuilder<PaletteGenerator?>(
        future: _generatePalette(),
        builder: (context, snapshot) {
          final textTheme = Theme.of(context).textTheme;

          final Color baseColor = snapshot.data?.dominantColor?.color ??
              snapshot.data?.vibrantColor?.color ??
              const Color(0xFF121212);

          return Scaffold(
            body: Container(
              color: theme.scaffoldBackgroundColor,
              child: SafeArea(
                child: Column(
                  children: [
                    // ================= HEADER ALBUM =================
                    SizedBox(
                      height: 400,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          // nền gradient từ màu chủ đạo của cover
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  baseColor,
                                  baseColor.withOpacity(0.75),
                                  isDark
                                      ? AppColor.darkBackground
                                      : AppColor.lightBackground,
                                ],
                              ),
                            ),
                          ),
                          // phủ cover mờ để blend màu
                          if (album.coverUrl != null &&
                              album.coverUrl!.isNotEmpty)
                            Opacity(
                              opacity: 0.25,
                              child: Image.network(
                                album.coverUrl!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          // lớp tối để chữ rõ
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  isDark
                                      ? Colors.black.withOpacity(0.2)
                                      : Colors.white.withOpacity(0.2),
                                  isDark
                                      ? Colors.black.withOpacity(0.7)
                                      : Colors.white.withOpacity(0.7),
                                ],
                              ),
                            ),
                          ),

                          // nút Play “float” góc phải dưới
                          // Positioned(
                          //   right: 24,
                          //   bottom: 12,
                          //   child: Container(
                          //     width: 64,
                          //     height: 64,
                          //     decoration: BoxDecoration(
                          //       color: AppColor.primary,
                          //       shape: BoxShape.circle,
                          //       boxShadow: [
                          //         BoxShadow(
                          //           color: AppColor.primary.withOpacity(0.6),
                          //           blurRadius: 12,
                          //           offset: const Offset(0, 4),
                          //         ),
                          //       ],
                          //     ),
                          //     child: const Icon(
                          //       Icons.play_arrow_rounded,
                          //       size: 36,
                          //       color: Colors.black,
                          //     ),
                          //   ),
                          // ),
                          // nút Play “float” góc phải dưới
                          Positioned(
                            right: 24,
                            bottom: 12,
                            child: InkWell(
                              onTap: () async {
                                final state =
                                    context.read<AlbumDetailCubit>().state;
                                if (state is AlbumDetailLoaded) {
                                  final songs = state.songs;

                                  await playQueueFromPage(
                                    context: context,
                                    queue: songs,
                                    initialIndex: 0,
                                    enableRadio:
                                        true, // cho phép auto-refill radio giống Artist
                                    emptyMessage:
                                        'Album hiện chưa có bài hát nào',
                                  );
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content:
                                          Text('Đang tải danh sách bài hát...'),
                                    ),
                                  );
                                }
                              },
                              customBorder: const CircleBorder(),
                              child: Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                  color: AppColor.primary,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: AppColor.primary.withOpacity(0.6),
                                      blurRadius: 12,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  size: 36,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ),


                          // foreground: back + cover + text, xếp theo cột
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // nút back góc trái trên
                                Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        Icons.arrow_back_ios_new_rounded,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                      onPressed: () => Navigator.pop(context),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                // cover vuông ở giữa
                                Center(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(18),
                                    child: album.coverUrl != null &&
                                            album.coverUrl!.isNotEmpty
                                        ? Image.network(
                                            album.coverUrl!,
                                            width: 240,
                                            height: 240,
                                            fit: BoxFit.cover,
                                          )
                                        : Container(
                                            width: 240,
                                            height: 240,
                                            color: Colors.grey.shade900,
                                            child: const Icon(
                                              Icons.album_rounded,
                                              size: 64,
                                              color: Colors.white70,
                                            ),
                                          ),
                                  ),
                                ),

                                const SizedBox(height: 14),

                                // title + artist + meta, phía dưới cover
                                Text(
                                  album.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.headlineSmall?.copyWith(
                                    color: isDark ? Colors.white : Colors.black,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                // Text(
                                //   // join tất cả nghệ sĩ trong album
                                //   (album.artists).join(', '),
                                //   style: textTheme.bodyMedium?.copyWith(
                                //     color: Colors.white,
                                //     fontWeight: FontWeight.w600,
                                //   ),
                                // ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatAlbumMeta(album),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ================= LIST TRACKS =================
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black : Colors.white,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(24),
                          ),
                        ),
                        child: BlocBuilder<AlbumDetailCubit, AlbumDetailState>(
                          builder: (context, state) {
                            if (state is AlbumDetailLoading) {
                              return Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              );
                            }

                            if (state is AlbumDetailError) {
                              return Center(
                                child: Text(
                                  state.message,
                                  style: TextStyle(
                                    color:
                                        isDark ? Colors.white70 : Colors.black,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              );
                            }

                            if (state is AlbumDetailLoaded) {
                              final songs = state.songs;

                              if (songs.isEmpty) {
                                return Center(
                                  child: Text(
                                    'Album hiện chưa có bài hát nào',
                                    style: TextStyle(
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black,
                                    ),
                                  ),
                                );
                              }

                              return ListView.separated(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                itemCount: songs.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final song = songs[index];
                                  return _AlbumSongRow(
                                    index: index + 1, // số thứ tự hiển thị
                                    song: song,
                                    onTap: () {
                                      final player =
                                          context.read<SongPlayerCubit>();
                                      player.setQueueAndPlay(
                                          queue: songs, initialIndex: index);
                                      Navigator.of(context, rootNavigator: true)
                                          .push(
                                        MaterialPageRoute(
                                          builder: (_) => SongPlayerPage(
                                            song: song,
                                            albumCoverUrl: album.coverUrl,
                                          ),
                                          // builder: (_) => BlocProvider(
                                          //   create: (_) => SongPlayerCubit(
                                          //     queue:
                                          //         songs, // 👈 queue = toàn bộ bài trong album
                                          //     initialIndex:
                                          //         index, // 👈 index thật trong list
                                          //   ),
                                          //   child: SongPlayerPage(
                                          //     song: song,
                                          //     albumCoverUrl: album
                                          //         .coverUrl, // dùng cover album
                                          //   ),
                                          // ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            }

                            return const SizedBox.shrink();
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
} 

class _AlbumSongRow extends StatelessWidget {
  final int index;
  final SongEntity song;
  final VoidCallback onTap;

  const _AlbumSongRow({
    required this.index,
    required this.song,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Text(
              index.toString(),
              style: textTheme.bodySmall?.copyWith(
                color: isDark ? Colors.white70 : Colors.black,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyLarge?.copyWith(
                    color: isDark ? Colors.white : Colors.black,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  song.artistsDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: isDark ? Colors.white70 : Colors.black,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Icon(
          //   Icons.more_vert_rounded,
          //   color: isDark ? Colors.white70 : Colors.black,
          // ),
          IconButton(
            icon: Icon(
              Icons.more_vert_rounded,
              color: isDark ? Colors.white70 : Colors.black,
            ),
            onPressed: () => showSongOptionsSheet(context, song: song, showBuy: true),
          ),

        ],
      ),
    );
  }
}
