import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/album_model.dart';
import 'package:mnect_admin/data/models/song_mini_model.dart';
import 'package:mnect_admin/data/service/album_service.dart';

class AlbumsPage extends StatefulWidget {
  const AlbumsPage({super.key});

  @override
  State<AlbumsPage> createState() => _AlbumsPageState();
}

class _AlbumsPageState extends State<AlbumsPage> {
  late final AlbumService _service;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _service = AlbumService();
  }

  Future<void> _changeStatus(AlbumModel album, String newStatus) async {
    setState(() => _isProcessing = true);
    try {
      await _service.updateStatus(albumId: album.id, status: newStatus);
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

  void _showDetails(AlbumModel album) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) {
        return Dialog(
          insetPadding: const EdgeInsets.all(24),
          child: SizedBox(
            width: 600,
            height: 500, // Dialog luôn có size rõ ràng -> không "no size"
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: title + nút close
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          album.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),

                // Nội dung cuộn
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Cover
                        if (album.coverUrl != null &&
                            album.coverUrl!.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              album.coverUrl!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) =>
                                  const Icon(Icons.broken_image, size: 40),
                            ),
                          ),

                        const SizedBox(height: 12),

                        // Info
                        Text(
                          'Artists: ${album.artistIds.join(", ")}',
                          style: const TextStyle(fontSize: 13),
                        ),
                        Text(
                          'Songs: ${album.songIds.length}',
                          style: const TextStyle(fontSize: 13),
                        ),
                        if (album.releaseDate != null)
                          Text(
                            'Release: ${_formatDateTime(album.releaseDate!)}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        Text(
                          'Status: ${album.status}',
                          style: const TextStyle(fontSize: 13),
                        ),
                        // if (album.createdBy != null)
                        //   Text(
                        //     'Created by: ${album.createdBy}',
                        //     style: const TextStyle(fontSize: 13),
                        //   ),

                        const SizedBox(height: 16),

                        const Text(
                          'Tracks',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 8),

                        FutureBuilder<List<SongMiniModel>>(
                          future: _service.fetchSongsOfAlbum(album.id),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                    ConnectionState.waiting &&
                                !snapshot.hasData) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            }

                            if (snapshot.hasError) {
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8.0),
                                child: Text('Error: ${snapshot.error}'),
                              );
                            }

                            final songs = snapshot.data ?? [];

                            if (songs.isEmpty) {
                              return const Padding(
                                padding: EdgeInsets.symmetric(vertical: 8.0),
                                child: Text(
                                  'No songs in this album',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.white70,
                                  ),
                                ),
                              );
                            }

                            // Dùng Column thường, tránh ListView trong scroll
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int index = 0;
                                    index < songs.length;
                                    index++) ...[
                                  if (index > 0) const Divider(height: 1),
                                  _buildTrackTile(
                                    index: index,
                                    song: songs[index],
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTrackTile({
    required int index,
    required SongMiniModel song,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Text(
        (index + 1).toString(),
        style: const TextStyle(fontSize: 13),
      ),
      title: Text(
        song.title,
        style: const TextStyle(fontSize: 14),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        'Duration: ${_formatDuration(song.duration)}   ·   Status: ${song.status}',
        style: const TextStyle(
          fontSize: 12,
          color: Colors.white70,
        ),
      ),
    );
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
              'Albums',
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
          'View and manage albums (cover, songs, status).',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        Expanded(
          child: StreamBuilder<List<AlbumModel>>(
            stream: _service.streamAlbums(),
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

              final albums = snapshot.data ?? [];

              if (albums.isEmpty) {
                return const Center(
                  child: Text('No albums'),
                );
              }

              return SingleChildScrollView(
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
                      DataColumn(label: Text('#Songs')), // 4
                      DataColumn(label: Text('Release')), // 5
                      DataColumn(label: Text('Status')), // 6
                      DataColumn(label: Text('Actions')), // 7
                    ],
                    rows: albums.map((a) {
                      return DataRow(
                        cells: [
                          // 1 - Cover
                          DataCell(
                            (a.coverUrl != null && a.coverUrl!.isNotEmpty)
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(
                                      a.coverUrl!,
                                      width: 72,
                                      height: 40,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, __, ___) => const Icon(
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
                          DataCell(Text(a.title)),
                          // 3 - Artists (id list, sau này có thể join tên)
                          DataCell(
                            Text(
                              a.artistIds.join(', '),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          // 4 - #Songs
                          DataCell(Text(a.songIds.length.toString())),
                          // 5 - Release
                          DataCell(
                            Text(
                              a.releaseDate != null
                                  ? _formatDateTime(a.releaseDate!)
                                  : '-',
                            ),
                          ),
                          // 6 - Status
                          DataCell(Text(a.status)),
                          // 7 - Actions
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Details',
                                  icon: const Icon(Icons.info_outline_rounded),
                                  onPressed: () => _showDetails(a),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Change status',
                                  onSelected: (value) =>
                                      _changeStatus(a, value),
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
                )
              );
            },
          ),
        ),
      ],
    );
  }

  String _formatDateTime(DateTime dt) {
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  }

    String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

}
