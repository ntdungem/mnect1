import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/service_locator.dart';

import 'add_to_playlist_sheet.dart';

Future<void> showSongOptionsSheet(
  BuildContext rootContext, {
  required SongEntity song,
  bool showBuy = false,
    bool showRequestDelete = false,
  VoidCallback? onRequestDelete,
}) async {
  final theme = Theme.of(rootContext);
  final isDark = rootContext.isDarkMode;

  final playlistsService = sl<PlaylistsFirebaseService>();

  await showModalBottomSheet(
    context: rootContext,
    backgroundColor: isDark ? const Color(0xFF181818) : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (sheetContext) {
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      song.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(
                Icons.playlist_add_rounded,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Add to playlist',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 14,
                ),
              ),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                await showAddToPlaylistSheet(
                  rootContext,
                  song: song,
                  playlistsService: playlistsService,
                );
              },
            ),
            ListTile(
              leading: Icon(
                Icons.queue_music_rounded,
                color: isDark ? Colors.white : Colors.black87,
              ),
              title: Text(
                'Add to queue',
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black,
                  fontSize: 14,
                ),
              ),
              onTap: () async {
                Navigator.of(sheetContext).pop();

                final player = rootContext.read<SongPlayerCubit>();
                await player.insertNext(song);

                ScaffoldMessenger.of(rootContext).showSnackBar(
                  const SnackBar(content: Text('Inserted to play immediately after')),
                );
              },
            ),
            if (showRequestDelete) ...[
              const Divider(height: 1),
              ListTile(
                leading:
                    const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: const Text(
                  'Request delete',
                  style: TextStyle(color: Colors.redAccent),
                ),
                onTap: () async {
                  Navigator.of(rootContext).pop();
                  onRequestDelete?.call();
                },
              ),
            ],
            if (showBuy) ...[
              ListTile(
                leading: Icon(
                  Icons.shopping_bag_outlined,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                title: Text(
                  'Buy song',
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black,
                    fontSize: 14,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  // TODO: mua bài
                },
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      );
    },
  );
}
