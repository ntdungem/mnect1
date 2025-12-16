import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/common/helpers/play_queue_helper.dart';
import 'package:mnect/common/helpers/playlist_upload_cover.dart';
import 'package:mnect/common/widgets/bottom_sheet/song_option_sheet.dart';
import 'package:mnect/core/configs/theme/app_color.dart';
import 'package:mnect/data/sources/playlists/playlists_firebase_service.dart';
import 'package:mnect/domain/entities/playlists/playlists.dart';
import 'package:mnect/domain/entities/song/song.dart';
import 'package:mnect/presentation/home/bloc/playlist_detail_cubit.dart';
import 'package:mnect/presentation/home/bloc/playlist_detail_state.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/song_player/pages/song_player.dart';
import 'package:mnect/service_locator.dart';
import 'package:palette_generator/palette_generator.dart';
import 'package:mnect/presentation/home/widget/my_playlists.dart'
    show SmartPlaylistCover, resolvePlaylistCoverUrl;

/// ───────────────── PlaylistDetailPage ─────────────────

class PlaylistDetailPage extends StatelessWidget {
  final PlaylistEntity? playlist;
  final String? playlistId;

  const PlaylistDetailPage({
    super.key,
    this.playlist,
    this.playlistId,
  }) : assert(
          playlist != null || playlistId != null,
          'Phải truyền vào playlist hoặc playlistId',
        );

  Future<PlaylistEntity?> _resolvePlaylist() async {
    // Nếu đã có playlist từ Home → dùng luôn
    if (playlist != null) return playlist;

    // Nếu chỉ có playlistId (từ Search) → query Firestore
    final doc = await FirebaseFirestore.instance
        .collection('playlists')
        .doc(playlistId!)
        .get();

    if (!doc.exists) return null;

    final data = doc.data()!;

    // Map tối thiểu, khớp với PlaylistEntity của bạn
    return PlaylistEntity(
      id: doc.id,
      title: data['title'] ?? '',
      coverUrl: data['coverUrl'],
      ownerId: data['ownerId'],
      isSystem: data['isSystem'] ?? false,
      songIds: (data['songIds'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PlaylistEntity?>(
      future: _resolvePlaylist(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (!snapshot.hasData) {
          return const Scaffold(
            body: Center(child: Text('Không tìm thấy playlist')),
          );
        }

        final resolvedPlaylist = snapshot.data!;

        // Không bọc BlocProvider ở đây nữa, chỉ để body tự tạo cubit
        return _PlaylistDetailBody(playlist: resolvedPlaylist);
      },
    );
  }
}

/// Data dùng cho header: cover + palette
class _HeaderCoverAndPalette {
  final String? coverUrl;
  final PaletteGenerator? palette;

  _HeaderCoverAndPalette({
    required this.coverUrl,
    required this.palette,
  });
}

/// ───────────────── _PlaylistDetailBody ─────────────────

class _PlaylistDetailBody extends StatefulWidget {
  final PlaylistEntity playlist;
  const _PlaylistDetailBody({super.key, required this.playlist});

  @override
  State<_PlaylistDetailBody> createState() => _PlaylistDetailBodyState();
}

class _PlaylistDetailBodyState extends State<_PlaylistDetailBody> {
  bool _isRemoving = false;

  /// Lấy coverUrl tốt nhất + generate palette từ ảnh đó
  // Future<_HeaderCoverAndPalette> _loadCoverAndPalette() async {
  //   final coverUrl = await resolvePlaylistCoverUrl(widget.playlist);

  //   if (coverUrl == null || coverUrl.isEmpty) {
  //     return _HeaderCoverAndPalette(coverUrl: null, palette: null);
  //   }

  //   try {
  //     final palette = await PaletteGenerator.fromImageProvider(
  //       NetworkImage(coverUrl),
  //       size: const Size(200, 200),
  //       maximumColorCount: 16,
  //     );
  //     return _HeaderCoverAndPalette(coverUrl: coverUrl, palette: palette);
  //   } catch (_) {
  //     return _HeaderCoverAndPalette(coverUrl: coverUrl, palette: null);
  //   }
  // }
  Future<_HeaderCoverAndPalette> _loadCoverAndPaletteFor(
    PlaylistEntity playlist, {
    String? fallbackCoverUrl,
  }) async {
    // final coverUrl = await resolvePlaylistCoverUrl(playlist);
    final resolved = await resolvePlaylistCoverUrl(playlist);

    final String? finalCoverUrl =
        (resolved != null && resolved.isNotEmpty) ? resolved : fallbackCoverUrl;

    if (finalCoverUrl == null || finalCoverUrl.isEmpty) {
      return _HeaderCoverAndPalette(coverUrl: null, palette: null);
    }
    // if (coverUrl == null || coverUrl.isEmpty) {
    //   return _HeaderCoverAndPalette(coverUrl: null, palette: null);
    // }

    try {
      final palette = await PaletteGenerator.fromImageProvider(
        NetworkImage(finalCoverUrl),
        size: const Size(200, 200),
        maximumColorCount: 16,
      );
      return _HeaderCoverAndPalette(coverUrl: finalCoverUrl, palette: palette);
    } catch (_) {
      return _HeaderCoverAndPalette(coverUrl: finalCoverUrl, palette: null);
    }
  }

  bool _isOwnerOf(PlaylistEntity p) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    return uid != null && p.ownerId == uid;
  }

  Future<void> _openEditSheet(
      BuildContext rootContext, PlaylistEntity p) async {
    final playlistsService = sl<PlaylistsFirebaseService>();
    final isDark = Theme.of(rootContext).brightness == Brightness.dark;

    await showModalBottomSheet(
      context: rootContext,
      backgroundColor: isDark ? const Color(0xFF151515) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 12),

              // ✅ toggle remove songs (My Favorites vẫn dùng được)
              ListTile(
                leading: Icon(_isRemoving ? Icons.close : Icons.delete_outline),
                title: Text(_isRemoving ? 'Exit remove mode' : 'Remove songs'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _isRemoving = !_isRemoving);
                },
              ),

              // ⛔ My Favorites (isSystem) chỉ cho remove songs
              if (!p.isSystem) ...[
                const Divider(height: 1),

                // Rename
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Rename playlist'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final controller = TextEditingController(text: p.title);

                    final newName = await showDialog<String?>(
                      context: rootContext,
                      builder: (dctx) => AlertDialog(
                        title: const Text('Rename playlist'),
                        content: TextField(
                          controller: controller,
                          decoration: const InputDecoration(
                            labelText: 'Playlist name',
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dctx, null),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () =>
                                Navigator.pop(dctx, controller.text.trim()),
                            child: const Text('Save'),
                          ),
                        ],
                      ),
                    );

                    if (newName == null || newName.isEmpty) return;
                    final messenger = ScaffoldMessenger.of(rootContext);

                    final result = await playlistsService.updatePlaylistTitle(
                        p.id, newName);
                    if (!mounted) return;
                    result.fold(
                      (err) => messenger.showSnackBar(
                        SnackBar(content: Text(err.toString())),
                      ),
                      (_) => messenger.showSnackBar(
                        const SnackBar(content: Text('Renamed')),
                      ),
                    );
                  },
                ),

                // Change cover
                ListTile(
                  leading: const Icon(Icons.image_outlined),
                  title: const Text('Change cover'),
                  onTap: () async {
                    Navigator.pop(ctx);

                    final picker = ImagePicker();
                    final picked = await picker.pickImage(
                      source: ImageSource.gallery,
                      imageQuality: 85,
                    );
                    if (picked == null) return;

                    final file = File(picked.path);
                    try {
                      final url = await uploadPlaylistCover(
                        playlistId: p.id,
                        file: file,
                      );
                      final messenger = ScaffoldMessenger.of(rootContext);

                      final result = await playlistsService
                          .updatePlaylistCoverUrl(p.id, url);

                      if (!mounted) return;
                      result.fold(
                        (err) => messenger.showSnackBar(
                          SnackBar(content: Text(err.toString())),
                        ),
                        (_) => messenger.showSnackBar(
                          const SnackBar(content: Text('Cover updated')),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(rootContext).showSnackBar(
                        SnackBar(content: Text('Upload failed: $e')),
                      );
                    }
                  },
                ),

                // Delete playlist
                ListTile(
                  leading:
                      const Icon(Icons.delete_forever, color: Colors.redAccent),
                  title: const Text('Delete playlist',
                      style: TextStyle(color: Colors.redAccent)),
                  onTap: () async {
                    Navigator.pop(ctx);

                    final ok = await showDialog<bool>(
                      context: rootContext,
                      builder: (dctx) => AlertDialog(
                        title: const Text('Delete playlist?'),
                        content: const Text('This action cannot be undone.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dctx, true),
                            child: const Text('Delete'),
                          ),
                        ],
                      ),
                    );

                    if (ok != true) return;

                    final messenger = ScaffoldMessenger.of(rootContext);
                    final navigator = Navigator.of(rootContext);

                    final result = await playlistsService.deletePlaylist(p.id);
                    if (!mounted) return;
                    result.fold(
                      (err) => messenger.showSnackBar(
                        SnackBar(content: Text(err.toString())),
                      ),
                      (_) {
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Deleted')),
                        );
                        navigator.pop(); // pop PlaylistDetailPage
                      },
                    );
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;

    return BlocProvider(
        create: (_) => PlaylistDetailCubit()..startWatching(widget.playlist.id),
        // child: FutureBuilder<_HeaderCoverAndPalette>(
        //   future: _loadCoverAndPaletteFor(),
        //   builder: (context, snapshot) {
        child: BlocBuilder<PlaylistDetailCubit, PlaylistDetailState>(
            builder: (context, st) {
          final currentPlaylist =
              (st is PlaylistDetailLoaded) ? st.playlist : widget.playlist;
          final loadedSongs =
              (st is PlaylistDetailLoaded) ? st.songs : <SongEntity>[];

          final String? fallbackCoverUrl = loadedSongs.isNotEmpty
              ? (loadedSongs.first.coverUrl?.isNotEmpty == true
                  ? loadedSongs.first.coverUrl
                  : (loadedSongs.first.imageUrl?.isNotEmpty == true
                      ? loadedSongs.first.imageUrl
                      : (loadedSongs.first.albumCoverUrl?.isNotEmpty == true
                          ? loadedSongs.first.albumCoverUrl
                          : null)))
              : null;
          return FutureBuilder<_HeaderCoverAndPalette>(
            key: ValueKey(
              '${currentPlaylist.id}_${currentPlaylist.coverUrl ?? ''}_${currentPlaylist.title}_${fallbackCoverUrl ?? ''}',
            ),
            future: _loadCoverAndPaletteFor(
              currentPlaylist,
              fallbackCoverUrl: fallbackCoverUrl,
            ),
            builder: (context, snapshot) {
              final headerData = snapshot.data;
              final palette = headerData?.palette;

              final Color baseColor = palette?.dominantColor?.color ??
                  palette?.vibrantColor?.color ??
                  const Color(0xFF121212);

              final String? overlayCoverUrl = headerData?.coverUrl;

              return Scaffold(
                body: Container(
                  color: theme.scaffoldBackgroundColor,
                  child: SafeArea(
                    child: Column(
                      children: [
                        SizedBox(
                          height: 360,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Gradient nền dựa trên palette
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

                              // overlay ảnh cover mờ (dùng cover đã resolve)
                              if (overlayCoverUrl != null &&
                                  overlayCoverUrl.isNotEmpty)
                                Opacity(
                                  opacity: 0.25,
                                  child: Image.network(
                                    overlayCoverUrl,
                                    fit: BoxFit.cover,
                                  ),
                                ),

                              // lớp tối để chữ rõ hơn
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

                              // nút back
                              Positioned(
                                top: 4,
                                left: 4,
                                child: IconButton(
                                  icon: Icon(
                                    Icons.arrow_back_ios_new_rounded,
                                    color: isDark ? Colors.white : Colors.black,
                                  ),
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                              BlocBuilder<PlaylistDetailCubit,
                                  PlaylistDetailState>(
                                builder: (context, st) {
                                  final p = (st is PlaylistDetailLoaded)
                                      ? st.playlist
                                      : currentPlaylist;
                                  final canEdit = _isOwnerOf(p);

                                  if (!canEdit) return const SizedBox.shrink();

                                  return Positioned(
                                    top: 4,
                                    right: 4,
                                    child: IconButton(
                                      icon: Icon(
                                        Icons.more_vert_rounded,
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                      ),
                                      onPressed: () =>
                                          _openEditSheet(context, p),
                                    ),
                                  );
                                },
                              ),

                              // 🔴 Cover vuông: dùng SmartPlaylistCover
                              Align(
                                alignment: const Alignment(0, -0.2),
                                // child: SmartPlaylistCover(
                                //   playlist: currentPlaylist,
                                //   size: 220,
                                //   borderRadius: 18,
                                // ),
                                child: _SmartPlaylistCoverWithFallback(
                                  playlist: currentPlaylist,
                                  fallbackCoverUrl: fallbackCoverUrl,
                                  size: 220,
                                  borderRadius: 18,
                                ),
                              ),

                              // title + subtitle
                              Positioned(
                                left: 24,
                                right: 120, // chừa chỗ nút play
                                bottom: 18,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      currentPlaylist.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.headlineSmall?.copyWith(
                                        color: isDark
                                            ? Colors.white
                                            : Colors.black,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Playlist',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // nút play tròn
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
                              //     child: Icon(
                              //       Icons.play_arrow_rounded,
                              //       size: 36,
                              //       color: isDark ? Colors.black : Colors.white,
                              //     ),
                              //   ),
                              // ),
                              Positioned(
                                right: 24,
                                bottom: 12,
                                child: InkWell(
                                  onTap: () async {
                                    final state = context
                                        .read<PlaylistDetailCubit>()
                                        .state;
                                    if (state is PlaylistDetailLoaded) {
                                      final songs = state.songs;

                                      await playQueueFromPage(
                                        context: context,
                                        queue: songs,
                                        initialIndex: 0,
                                        enableRadio:
                                            true, // tự refill radio sau khi hết playlist
                                        emptyMessage:
                                            'Playlist hiện chưa có bài hát nào',
                                      );
                                    } else {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                              'Đang tải danh sách bài hát...'),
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
                                          color:
                                              AppColor.primary.withOpacity(0.6),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      Icons.play_arrow_rounded,
                                      size: 36,
                                      color:
                                          isDark ? Colors.black : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // phần list bài hát
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: isDark ? Colors.black : Colors.white,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(24),
                              ),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 12, 16, 4),
                                  child: Row(
                                    children: const [
                                      // tuỳ bạn muốn thêm gì ở đây
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: BlocBuilder<PlaylistDetailCubit,
                                      PlaylistDetailState>(
                                    builder: (context, state) {
                                      if (state is PlaylistDetailLoading) {
                                        return Center(
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: isDark
                                                ? Colors.white
                                                : Colors.black,
                                          ),
                                        );
                                      }

                                      if (state is PlaylistDetailFailure) {
                                        return Center(
                                          child: Text(
                                            state.message,
                                            style: TextStyle(
                                              color: isDark
                                                  ? Colors.white70
                                                  : Colors.black,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        );
                                      }

                                      if (state is PlaylistDetailLoaded) {
                                        final songs = state.songs;

                                        if (songs.isEmpty) {
                                          return Center(
                                            child: Text(
                                              'Playlist hiện chưa có bài hát nào',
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
                                            final playlistsService =
                                                sl<PlaylistsFirebaseService>();
                                            final p = state.playlist;
                                            final rootContext = context;

                                            // return _SongRow(
                                            //   song: song,
                                            return _SongRow(
                                              song: song,
                                              removing: _isRemoving,
                                              onRemove: () async {
                                                final messenger =
                                                    ScaffoldMessenger.of(
                                                        rootContext);
                                                final result =
                                                    await playlistsService
                                                        .removeSongFromPlaylist(
                                                            p.id, song.id);

                                                if (!mounted) return;

                                                result.fold(
                                                  (err) =>
                                                      // ScaffoldMessenger.of(context)
                                                      messenger.showSnackBar(
                                                    SnackBar(
                                                        content: Text(
                                                            err.toString())),
                                                  ),
                                                  (_) =>
                                                      // ScaffoldMessenger.of(context)
                                                      messenger.showSnackBar(
                                                    const SnackBar(
                                                        content:
                                                            Text('Removed')),
                                                  ),
                                                );
                                              },
                                              onTap: () {
                                                final player = context
                                                    .read<SongPlayerCubit>();
                                                player.setQueueAndPlay(
                                                  queue: songs,
                                                  initialIndex: index,
                                                );

                                                Navigator.of(
                                                  context,
                                                  rootNavigator: true,
                                                ).push(
                                                  MaterialPageRoute(
                                                    builder: (_) =>
                                                        SongPlayerPage(
                                                      song: song,
                                                    ),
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
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        }));
  }
}

/// ───────────────── Row bài hát ─────────────────

class _SongRow extends StatelessWidget {
  final SongEntity song;
  final VoidCallback onTap;
  final bool removing;
  final VoidCallback? onRemove;

  const _SongRow({
    required this.song,
    required this.onTap,
    this.removing = false,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = context.isDarkMode;

    return InkWell(
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: song.coverUrl != null && song.coverUrl!.isNotEmpty
                ? Image.network(
                    song.coverUrl!,
                    width: 56,
                    height: 56,
                    fit: BoxFit.cover,
                  )
                : Container(
                    width: 56,
                    height: 56,
                    color: Colors.grey.shade800,
                    child: const Icon(
                      Icons.music_note_rounded,
                      color: Colors.white70,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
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
                    fontWeight: FontWeight.w600,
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
          // IconButton(
          //   icon: Icon(
          //     Icons.more_vert_rounded,
          //     color: isDark ? Colors.white70 : Colors.black,
          //   ),
          //   onPressed: () => showSongOptionsSheet(context, song: song, showBuy: true),
          // ),
          if (removing)
            IconButton(
              icon: const Icon(Icons.remove_circle_outline,
                  color: Colors.redAccent),
              onPressed: onRemove,
            )
          else
            IconButton(
              icon: Icon(
                Icons.more_vert_rounded,
                color: isDark ? Colors.white70 : Colors.black,
              ),
              onPressed: () => showSongOptionsSheet(
                context,
                song: song,
                showBuy: true,
              ),
            ),
        ],
      ),
    );
  }
}

class _SmartPlaylistCoverWithFallback extends StatelessWidget {
  const _SmartPlaylistCoverWithFallback({
    required this.playlist,
    required this.fallbackCoverUrl,
    required this.size,
    required this.borderRadius,
  });

  final PlaylistEntity playlist;
  final String? fallbackCoverUrl;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    // Nếu playlist đã có cover upload thật → dùng luôn
    final String? pCover =
        (playlist.coverUrl != null && playlist.coverUrl!.isNotEmpty)
            ? playlist.coverUrl
            : null;

    final String? coverToShow = pCover ?? fallbackCoverUrl;

    if (coverToShow != null && coverToShow.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.network(
          coverToShow,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => SmartPlaylistCover(
            playlist: playlist,
            size: size,
            borderRadius: borderRadius,
          ),
        ),
      );
    }

    // fallback cuối cùng: SmartPlaylistCover (placeholder/collage nếu có)
    return SmartPlaylistCover(
      playlist: playlist,
      size: size,
      borderRadius: borderRadius,
    );
  }
}
