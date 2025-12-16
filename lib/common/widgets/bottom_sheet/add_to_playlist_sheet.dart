import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/widget/my_playlists.dart'
    show SmartPlaylistCover, resolvePlaylistCoverUrl;


Future<void> showAddToPlaylistSheet(
  BuildContext rootContext, {
  required SongEntity song,
  required PlaylistsFirebaseService playlistsService,
}) async {
  // LUÔN dùng rootContext cho Theme, Navigator, ScaffoldMessenger
  final theme = Theme.of(rootContext);
  final isDark = theme.brightness == Brightness.dark;
  final textColor = isDark ? Colors.white : Colors.black;
  final secondaryTextColor = isDark ? Colors.white70 : Colors.black54;

  // Hỏi trước xem bài này đang nằm trong My Favorites chưa
  final favEither = await playlistsService.isSongInMyFavorites(song.id);
  final bool isInMyFavorites = favEither.fold((_) => false, (v) => v as bool);

  await showModalBottomSheet(
    context: rootContext,
    isScrollControlled: true,
    backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return DraggableScrollableSheet(
        expand: false,
        minChildSize: 0.35,
        initialChildSize: 0.5,
        maxChildSize: 0.8,
        builder: (sheetInnerContext, scrollController) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Text(
                  'Add to playlist',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),

                // 1. My Favorites (lazy create + icon theo trạng thái)
                ListTile(
                  leading: Icon(
                    isInMyFavorites ? Icons.favorite : Icons.favorite_border,
                    color: isInMyFavorites ? Colors.pinkAccent : textColor,
                  ),
                  title: Text(
                    isInMyFavorites
                        ? 'Remove from My Favorites'
                        : 'Add to My Favorites',
                    style: TextStyle(
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () async {
                    Navigator.of(rootContext).pop();

                    final result =
                        await playlistsService.toggleSongInMyFavorites(song.id);

                    result.fold(
                      (err) {
                        ScaffoldMessenger.of(rootContext).showSnackBar(
                          SnackBar(content: Text(err.toString())),
                        );
                      },
                      (isNowFav) {
                        ScaffoldMessenger.of(rootContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              (isNowFav as bool)
                                  ? 'Added to My Favorites'
                                  : 'Removed from My Favorites',
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                const Divider(height: 1),

                // 2. New playlist
                ListTile(
                  leading: const Icon(Icons.add),
                  title: Text(
                    'New playlist',
                    style: TextStyle(color: textColor),
                  ),
                  onTap: () async {
                    final titleController = TextEditingController();

                    final newTitle = await showDialog<String?>(
                      context: rootContext,
                      builder: (dialogContext) {
                        return AlertDialog(
                          title: const Text('New playlist'),
                          content: TextField(
                            controller: titleController,
                            decoration: const InputDecoration(
                              labelText: 'Playlist name',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () =>
                                  Navigator.of(dialogContext).pop(null),
                              child: const Text('Cancel'),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.of(dialogContext)
                                  .pop(titleController.text.trim()),
                              child: const Text('Create'),
                            ),
                          ],
                        );
                      },
                    );

                    if (newTitle == null || newTitle.isEmpty) return;

                    final created =
                        await playlistsService.createUserPlaylist(newTitle);

                    await created.fold(
                      (err) async {
                        ScaffoldMessenger.of(rootContext).showSnackBar(
                          SnackBar(content: Text(err.toString())),
                        );
                      },
                      (playlistEntity) async {
                        await playlistsService.addSongToPlaylist(
                          (playlistEntity as PlaylistEntity).id,
                          song.id,
                        );
                        Navigator.of(rootContext).pop(); // đóng sheet
                        ScaffoldMessenger.of(rootContext).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Added to "${playlistEntity.title}"',
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
                const Divider(height: 1),

                const SizedBox(height: 8),
                Text(
                  'Your playlists',
                  style: theme.textTheme.labelLarge,
                ),
                const SizedBox(height: 4),

                // 3. Danh sách playlist cá nhân (không bao gồm My Favorites)
                Expanded(
                  child: FutureBuilder<Either>(
                    future: playlistsService.getUserPlaylists(),
                    builder: (ctx, snapshot) {
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(strokeWidth: 2),
                        );
                      }

                      final either = snapshot.data!;
                      return either.fold(
                        (err) => Center(child: Text(err.toString())),
                        (list) {
                          final playlists = (list as List<PlaylistEntity>)
                              .where((p) => !p.isSystem)
                              .toList();

                          if (playlists.isEmpty) {
                            return Center(
                              child: Text(
                                'You don\'t have any playlist yet',
                                style: TextStyle(color: secondaryTextColor),
                              ),
                            );
                          }

                          return ListView.separated(
                            controller: scrollController,
                            itemBuilder: (ctx, index) {
                              final p = playlists[index];

                              final List<dynamic> rawIds =
                                  (p.songIds ?? []) as List<dynamic>;
                              final List<String> idStrings =
                                  rawIds.map((e) => e.toString()).toList();

                              final bool inThisPlaylist =
                                  idStrings.contains(song.id);

                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () async {
                                  if (inThisPlaylist) {
                                    Navigator.of(rootContext).pop();
                                    ScaffoldMessenger.of(rootContext)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'This song is already in "${p.title}"',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  Navigator.of(rootContext).pop();

                                  final result =
                                      await playlistsService.addSongToPlaylist(
                                    p.id,
                                    song.id,
                                  );

                                  result.fold(
                                    (err) {
                                      ScaffoldMessenger.of(rootContext)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(err.toString()),
                                        ),
                                      );
                                    },
                                    (_) {
                                      ScaffoldMessenger.of(rootContext)
                                          .showSnackBar(
                                        SnackBar(
                                          content:
                                              Text('Added to "${p.title}"'),
                                        ),
                                      );
                                    },
                                  );
                                },
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Row(
                                    children: [
                                      // cover
                                      // Container(
                                      //   width: 48,
                                      //   height: 48,
                                      //   decoration: BoxDecoration(
                                      //     color: Colors.grey.shade800,
                                      //     borderRadius:
                                      //         BorderRadius.circular(8),
                                      //   ),
                                      //   child: p.coverUrl != null &&
                                      //           p.coverUrl!.isNotEmpty
                                      //       ? ClipRRect(
                                      //           borderRadius:
                                      //               BorderRadius.circular(8),
                                      //           child: Image.network(
                                      //             p.coverUrl!,
                                      //             fit: BoxFit.cover,
                                      //             errorBuilder: (_, __, ___) =>
                                      //                 const Icon(
                                      //               Icons.music_note,
                                      //               color: Colors.white70,
                                      //             ),
                                      //           ),
                                      //         )
                                      //       : const Icon(
                                      //           Icons.music_note,
                                      //           color: Colors.white70,
                                      //         ),
                                      // ),
                                      SizedBox(
                                        width: 48,
                                        height: 48,
                                        // child: ClipRRect(
                                        //   borderRadius:
                                        //       BorderRadius.circular(8),
                                          child: SmartPlaylistCover(
                                            playlist: p,
                                            // nếu widget của bạn dùng param khác (size/dimension/width/height)
                                            // thì đổi cho khớp. Ý là: render cover theo đúng logic playlist_detail.
                                          ),
                                        ),
                                      // ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          p.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textColor,
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      if (inThisPlaylist) ...[
                                        const SizedBox(width: 8),
                                        Icon(
                                          Icons.check,
                                          size: 18,
                                          color: secondaryTextColor,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 4),
                            itemCount: playlists.length,
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
