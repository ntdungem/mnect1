import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/song_model.dart';
import 'package:mnect_admin/data/models/artist_model.dart';
import 'package:mnect_admin/data/models/album_model.dart';
import 'package:mnect_admin/data/service/album_service.dart';
import 'package:mnect_admin/data/service/artist_service.dart';
import 'package:mnect_admin/data/service/song_service.dart';

class SongsPage extends StatefulWidget {
  const SongsPage({super.key});

  @override
  State<SongsPage> createState() => _SongsPageState();
}

class _SongsPageState extends State<SongsPage> {
  late final SongService _songService;
  late final ArtistService _artistService;
  late final AlbumService _albumService;

  bool _isProcessing = false;

  // cache
  Map<String, ArtistModel> _artistMap = {};
  Map<String, AlbumModel> _albumMap = {};
  StreamSubscription<List<ArtistModel>>? _artistSub;
  StreamSubscription<List<AlbumModel>>? _albumSub;

  @override
  void initState() {
    super.initState();
    _songService = SongService();
    _artistService = ArtistService();
    _albumService = AlbumService();

    // listen artists
    _artistSub = _artistService.streamArtists().listen((artists) {
      setState(() {
        _artistMap = {
          for (final a in artists) a.id: a,
        };
      });
    });

    // listen albums
    _albumSub = _albumService.streamAlbums().listen((albums) {
      setState(() {
        _albumMap = {
          for (final a in albums) a.id: a,
        };
      });
    });
  }

  @override
  void dispose() {
    _artistSub?.cancel();
    _albumSub?.cancel();
    super.dispose();
  }

  Future<void> _changeStatus(SongModel song, String newStatus) async {
    setState(() => _isProcessing = true);
    try {
      await _songService.updateStatus(songId: song.id, status: newStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated status to $newStatus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  // Lấy tên nghệ sĩ từ cache, fallback sang ID nếu chưa load
  String _getArtistNames(SongModel song) {
    if (song.artistIds.isEmpty) return '-';
    if (_artistMap.isEmpty) {
      // cache chưa load → tạm hiển thị ID
      return song.artistIds.join(', ');
    }
    return song.artistIds.map((id) => _artistMap[id]?.name ?? id).join(', ');
  }

  // Lấy tên album từ cache
  String _getAlbumName(SongModel song) {
    if (song.albumId == null || song.albumId!.isEmpty) return '-';
    final album = _albumMap[song.albumId];
    return album?.title ?? song.albumId!;
  }

  // Lấy coverUrl: ưu tiên cover của song, nếu không có lấy cover album
  String? _getCoverUrl(SongModel song) {
    if (song.imageUrl != null && song.imageUrl!.isNotEmpty) {
      return song.imageUrl;
    }
    if (song.albumId != null &&
        _albumMap[song.albumId] != null &&
        _albumMap[song.albumId]!.coverUrl != null &&
        _albumMap[song.albumId]!.coverUrl!.isNotEmpty) {
      return _albumMap[song.albumId]!.coverUrl;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Row(
          children: [
            const Text(
              'Songs',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 16),
            if (_isProcessing)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 16),
        const Text(
          'View and manage songs (cover, artists, album, duration, price, status).',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        Expanded(
          child: StreamBuilder<List<SongModel>>(
            stream: _songService.streamSongs(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Text('Error: ${snapshot.error}'),
                );
              }

              final songs = snapshot.data ?? [];

              if (songs.isEmpty) {
                return const Center(
                  child: Text('No songs'),
                );
              }

              // 👉 Scroll dọc + ngang: không còn cảm giác "giới hạn số dòng"
              return Scrollbar(
                thumbVisibility: true,
                child: SingleChildScrollView(
                  scrollDirection: Axis.vertical,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: MediaQuery.of(context).size.width - 280,
                      ),
                      child: DataTable(
                        headingRowColor: MaterialStateProperty.resolveWith(
                          (states) => Colors.white12,
                        ),
                        columns: const [
                          DataColumn(label: Text('Cover')), // 1
                          DataColumn(label: Text('Title')), // 2
                          DataColumn(label: Text('Artists')), // 3
                          DataColumn(label: Text('Album')), // 4
                          DataColumn(label: Text('Duration')), // 5
                          DataColumn(label: Text('Price')), // 6
                          DataColumn(label: Text('Status')), // 7
                          DataColumn(label: Text('Actions')), // 8
                        ],
                        rows: songs.map((s) {
                          final coverUrl = _getCoverUrl(s);
                          final artistNames = _getArtistNames(s);
                          final albumName = _getAlbumName(s);

                          return DataRow(
                            cells: [
                              // 1 - Cover (song or album)
                              DataCell(
                                coverUrl != null
                                    ? ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: Image.network(
                                          coverUrl,
                                          width: 56,
                                          height: 40,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                                  Icons.broken_image_outlined),
                                        ),
                                      )
                                    : const Text(
                                        'No cover',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.white54,
                                        ),
                                      ),
                              ),

                              // 2 - Title
                              DataCell(
                                SizedBox(
                                  width: 160,
                                  child: Text(
                                    s.title,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),

                              // 3 - Artists (names)
                              DataCell(
                                SizedBox(
                                  width: 180,
                                  child: Text(
                                    artistNames,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),

                              // 4 - Album (name)
                              DataCell(
                                SizedBox(
                                  width: 140,
                                  child: Text(
                                    albumName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),

                              // 5 - Duration
                              DataCell(
                                Text(_formatDuration(s.duration)),
                              ),

                              // 6 - Price
                              DataCell(
                                Text('${s.price}'),
                              ),

                              // 7 - Status
                              DataCell(
                                Text(s.status),
                              ),

                              // 8 - Actions
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PopupMenuButton<String>(
                                      tooltip: 'Change status',
                                      onSelected: (value) =>
                                          _changeStatus(s, value),
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'published',
                                          child: Text('Set published'),
                                        ),
                                        PopupMenuItem(
                                          value: 'pending',
                                          child: Text('Set pending'),
                                        ),
                                        PopupMenuItem(
                                          value: 'rejected',
                                          child: Text('Set rejected'),
                                        ),
                                        PopupMenuItem(
                                          value: 'draft',
                                          child: Text('Set draft'),
                                        ),
                                      ],
                                      child: const Icon(
                                        Icons.more_vert,
                                        size: 20,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
