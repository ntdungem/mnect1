import 'dart:ffi';
import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/constants/app_url.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/bloc/my_playlists_cubit.dart';
import 'package:mnect/presentation/home/bloc/my_playlists_state.dart';
import 'package:mnect/presentation/home/widget/playlist_detail.dart';
import 'package:mnect/service_locator.dart';

class MyPlaylistsSection extends StatelessWidget {
  const MyPlaylistsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    final user = FirebaseAuth.instance.currentUser;

    return BlocProvider(
      create: (_) => MyPlaylistsCubit()..startWatching(),
      child: BlocBuilder<MyPlaylistsCubit, MyPlaylistsState>(
        builder: (context, state) {
          if (state is MyPlaylistsLoading) {
            // bạn có thể return shimmer ở đây, còn không thì ẩn luôn
            return const SizedBox.shrink();
          }

          if (state is MyPlaylistsFailure || state is MyPlaylistsEmpty) {
            // Không có playlist -> ẩn cả block như yêu cầu
            return const SizedBox.shrink();
          }

          if (state is MyPlaylistsLoaded) {
            final playlists = state.playlists;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your playlists',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          color: isDark ? Colors.white : Colors.black,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 8),

                // Grid 2 cột – auto fit chiều cao
                GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: playlists.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, // 🔹 2 cột
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    // rộng hơn, thấp hơn -> giống card dài như hình bạn gửi
                    childAspectRatio: 3.6,
                  ),
                  itemBuilder: (context, index) {
                    final playlist = playlists[index];
                    return _PlaylistTile(playlist: playlist);
                  },
                ),
              ],
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _PlaylistTile extends StatelessWidget {
  final PlaylistEntity playlist;
  const _PlaylistTile({required this.playlist});

  bool get _isLikedSongs =>
      playlist.isSystem && playlist.title.toLowerCase().contains('like');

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
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          // Liked Songs: gradient, Playlist thường: nền tối
          gradient: _isLikedSongs
              ? LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColor.primary,
                    AppColor.primary.withOpacity(0.3),
                  ],
                )
              : null,
          color: _isLikedSongs
              ? null
              : isDark
                  ? Color(0xFF181818)
                  : const Color.fromARGB(255, 246, 246, 246),
        ),
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            // Cover
            // ClipRRect(
            //   borderRadius: BorderRadius.circular(10),
            //   child: AspectRatio(
            //     aspectRatio: 1,
            //     child: _isLikedSongs
            //         ? Container(
            //             color: isDark? Colors.white.withOpacity(0.2): Colors.black,
            //             child: Icon(
            //               Icons.favorite,
            //               color: isDark? Colors.white:Colors.black,
            //             ),
            //           )
            //         : (playlist.coverUrl != null
            //             ? Image.network(
            //                 playlist.coverUrl!,
            //                 fit: BoxFit.cover,
            //               )
            //             : Icon(
            //               Icons.music_note,
            //               color: Colors.white,
            //             )),
            //   ),
            // ),
            if (_isLikedSongs)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    color:
                        isDark ? Colors.white.withOpacity(0.2) : Colors.black,
                    child: Icon(
                      Icons.favorite,
                      color: isDark ? Colors.white : Colors.black,
                    ),
                  ),
                ),
              )
            else
              SmartPlaylistCover(
                playlist: playlist,
                size: 56,
                // borderRadius: 10,
              ),
            const SizedBox(width: 10),

            // Title
            Expanded(
              child: Text(
                playlist.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// class SmartPlaylistCover extends StatelessWidget {
//   final PlaylistEntity playlist;
//   final double size;
//   final double borderRadius;

//   const SmartPlaylistCover({
//     super.key,
//     required this.playlist,
//     this.size = 56,
//     this.borderRadius = 8,
//   });

//   @override
//   Widget build(BuildContext context) {
//     // 1. Nếu coverUrl trong DB có sẵn → ưu tiên dùng luôn
//     if (playlist.coverUrl != null && playlist.coverUrl!.isNotEmpty) {
//       return _buildClip(
//         child: Image.network(
//           playlist.coverUrl!,
//           width: size,
//           height: size,
//           fit: BoxFit.cover,
//           errorBuilder: (_, __, ___) => _buildPlaceholder(),
//         ),
//       );
//     }

//     // 2. Không có songIds → cover mặc định
//     final songIds = (playlist.songIds ?? []).cast<String>();
//     if (songIds.isEmpty) {
//       return _buildPlaceholder();
//     }

//     final firstSongId = songIds.first;

//     // 3. Lấy danh sách bài hát của playlist, chọn bài đầu tiên làm cover
//     return FutureBuilder<Either>(
//       future: sl<PlaylistsFirebaseService>().getPlaylistSongs(playlist.id),
//       builder: (context, snapshot) {
//         if (!snapshot.hasData) {
//           return _buildPlaceholder(isLoading: true);
//         }

//         final either = snapshot.data!;

//         return either.fold(
//           (_) => _buildPlaceholder(), // lỗi → placeholder
//           (data) {
//             final List<SongEntity> songs = (data as List).cast<SongEntity>();

//             if (songs.isEmpty) {
//               return _buildPlaceholder();
//             }

//             // ưu tiên đúng bài có id = firstSongId, fallback = bài đầu tiên list
//             SongEntity? picked;
//             for (final s in songs) {
//               if (s.id == firstSongId) {
//                 picked = s;
//                 break;
//               }
//             }
//             picked ??= songs.first;

//             // Lấy url ảnh từ bài chọn
//             final coverUrl = (picked.albumCoverUrl?.isNotEmpty == true)
//                 ? picked.albumCoverUrl!
//                 : (picked.coverUrl ?? '');

//             if (coverUrl.isEmpty) {
//               return _buildPlaceholder();
//             }

//             return _buildClip(
//               child: Image.network(
//                 coverUrl,
//                 width: size,
//                 height: size,
//                 fit: BoxFit.cover,
//                 errorBuilder: (_, __, ___) => _buildPlaceholder(),
//               ),
//             );
//           },
//         );
//       },
//     );
//   }

//   // ==== Helpers ====

//   Widget _buildClip({required Widget child}) {
//     return ClipRRect(
//       borderRadius: BorderRadius.circular(borderRadius),
//       child: SizedBox(
//         width: size,
//         height: size,
//         child: child,
//       ),
//     );
//   }

//   Widget _buildPlaceholder({bool isLoading = false}) {
//     return _buildClip(
//       child: Container(
//         color: Colors.grey.shade800,
//         alignment: Alignment.center,
//         child: isLoading
//             ? const SizedBox(
//                 width: 16,
//                 height: 16,
//                 child: CircularProgressIndicator(
//                   strokeWidth: 2,
//                   valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
//                 ),
//               )
//             : const Icon(
//                 Icons.music_note,
//                 color: Colors.white70,
//               ),
//       ),
//     );
//   }
// }
class SmartPlaylistCover extends StatelessWidget {
  final PlaylistEntity playlist;
  final double size;
  final double borderRadius;

  const SmartPlaylistCover({
    super.key,
    required this.playlist,
    this.size = 56,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: resolvePlaylistCoverUrl(playlist),
      builder: (context, snapshot) {
        final coverUrl = snapshot.data;

        if (snapshot.connectionState == ConnectionState.waiting &&
            coverUrl == null) {
          return _buildPlaceholder(isLoading: true);
        }

        if (coverUrl == null || coverUrl.isEmpty) {
          return _buildPlaceholder();
        }

        return _buildClip(
          child: Image.network(
            coverUrl,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => _buildPlaceholder(),
          ),
        );
      },
    );
  }

  Widget _buildClip({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: child,
      ),
    );
  }

  Widget _buildPlaceholder({bool isLoading = false}) {
    return _buildClip(
      child: Container(
        color: Colors.grey.shade800,
        alignment: Alignment.center,
        child: isLoading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                ),
              )
            : const Icon(
                Icons.music_note,
                color: Colors.white70,
              ),
      ),
    );
  }
}

/// Trả về coverUrl “tốt nhất” cho playlist:
/// 1. Nếu playlist.coverUrl có sẵn → dùng luôn
/// 2. Nếu không, nhưng có songIds → lấy ảnh bài đầu tiên
/// 3. Nếu không có gì → trả null
Future<String?> resolvePlaylistCoverUrl(PlaylistEntity playlist) async {
  // 1. Ưu tiên coverUrl lưu trong DB
  if (playlist.coverUrl != null && playlist.coverUrl!.isNotEmpty) {
    return playlist.coverUrl!;
  }

  // 2. Nếu không có songIds → coi như không có cover
  final songIds = (playlist.songIds ?? []).cast<String>();
  if (songIds.isEmpty) return null;

  final firstSongId = songIds.first;

  final service = sl<PlaylistsFirebaseService>();
  final either = await service.getPlaylistSongs(playlist.id);

  return await either.fold(
    (_) async => null,
    (data) async {
      final List<SongEntity> songs = (data as List).cast<SongEntity>();
      if (songs.isEmpty) return null;

      // ưu tiên bài có id = firstSongId, fallback: bài đầu tiên
      SongEntity? picked;
      for (final s in songs) {
        if (s.id == firstSongId) {
          picked = s;
          break;
        }
      }
      picked ??= songs.first;

      final coverUrl = (picked.albumCoverUrl?.isNotEmpty == true)
          ? picked.albumCoverUrl!
          : (picked.coverUrl ?? '');

      return coverUrl.isNotEmpty ? coverUrl : null;
    },
  );
}
