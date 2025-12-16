import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/artist_model.dart';
import 'package:mnect_admin/data/service/artist_service.dart';

class ArtistsPage extends StatefulWidget {
  const ArtistsPage({super.key});

  @override
  State<ArtistsPage> createState() => _ArtistsPageState();
}

class _ArtistsPageState extends State<ArtistsPage> {
  late final ArtistService _service;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _service = ArtistService();
  }

  Future<void> _changeStatus(
    ArtistModel artist,
    String newStatus,
  ) async {
    setState(() => _isProcessing = true);
    try {
      await _service.updateStatus(
        artistId: artist.id,
        status: newStatus,
      );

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

  void _showBio(ArtistModel artist) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(artist.name),
        content: SingleChildScrollView(
          child: Text(artist.bio ?? 'No bio'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          )
        ],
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
              'Artists',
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
          'View and manage artists (status, bio, followers).',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        // Body
        Expanded(
          child: StreamBuilder<List<ArtistModel>>(
            stream: _service.streamArtists(),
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

              final artists = snapshot.data ?? [];

              if (artists.isEmpty) {
                return const Center(
                  child: Text('No artists'),
                );
              }

              return SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child:SingleChildScrollView(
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
                      DataColumn(label: Text('Avatar')),
                      DataColumn(label: Text('Cover')), // 2
                      DataColumn(label: Text('Name')),
                      DataColumn(label: Text('Followers')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Owner User')),
                      DataColumn(label: Text('Actions')),
                    ],
                    rows: artists.map((a) {
                      return DataRow(
                        cells: [
                          // // Avatar
                          // DataCell(
                          //   a.avatarUrl != null && a.avatarUrl!.isNotEmpty
                          //       ? ClipRRect(
                          //           borderRadius: BorderRadius.circular(999),
                          //           child: Image.network(
                          //             a.avatarUrl!,
                          //             width: 40,
                          //             height: 40,
                          //             fit: BoxFit.cover,
                          //           ),
                          //         )
                          //       : const Icon(Icons.person_outline),
                          // ),
                          // 1 - Avatar
                          DataCell(
                            (a.avatarUrl != null && a.avatarUrl!.isNotEmpty)
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: Image.network(
                                      a.avatarUrl!,
                                      width: 40,
                                      height: 40,
                                      fit: BoxFit.cover,
                                      loadingBuilder:
                                          (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          // ảnh đã load xong
                                          return child;
                                        }
                                        // đang load → hiện vòng tròn nhỏ
                                        return const SizedBox(
                                          width: 40,
                                          height: 40,
                                          child: Center(
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            ),
                                          ),
                                        );
                                      },
                                      errorBuilder: (_, __, ___) =>
                                          const Icon(Icons.person_outline),
                                    ),
                                  )
                                : const Icon(Icons.person_outline),
                          ),

                          // 2 - Cover
                          // DataCell(
                          //   (a.coversUrl != null && a.coversUrl!.isNotEmpty)
                          //       ? ClipRRect(
                          //           borderRadius: BorderRadius.circular(8),
                          //           child: Image.network(
                          //             a.coversUrl!,
                          //             width: 72,
                          //             height: 40,
                          //             fit: BoxFit.cover,
                          //             errorBuilder: (_, __, ___) => const Icon(
                          //                 Icons.broken_image,
                          //                 size: 18),
                          //           ),
                          //         )
                          //       : const Text(
                          //           'No cover',
                          //           style: TextStyle(
                          //               fontSize: 12, color: Colors.white54),
                          //         ),
                          // ),
                          // 1 - Avatar
                          DataCell(
                            (a.avatarUrl != null && a.avatarUrl!.isNotEmpty)
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(999),
                                    child: Image.network(
                                      a.coversUrl!,
                                      width: 40,
                                      height: 40,
                                      fit: BoxFit.cover,
                                      loadingBuilder:
                                          (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          // ảnh đã load xong
                                          return child;
                                        }
                                        // đang load → hiện vòng tròn nhỏ
                                        return const SizedBox(
                                          width: 40,
                                          height: 40,
                                          child: Center(
                                            child: SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2),
                                            ),
                                          ),
                                        );
                                      },
                                      errorBuilder: (_, __, ___) =>
                                          const Icon(Icons.person_outline),
                                    ),
                                  )
                                : const Icon(Icons.person_outline),
                          ),

                          // Name
                          DataCell(Text(a.name)),
                          // Followers
                          DataCell(Text(a.followers.toString())),
                          // Status
                          DataCell(Text(a.status)),
                          // Owner user
                          DataCell(Text(a.ownerUserId ?? '-')),
                          // Actions
                          DataCell(
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'View bio',
                                  icon: const Icon(Icons.description_outlined),
                                  onPressed: () => _showBio(a),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'Change status',
                                  onSelected: (value) =>
                                      _changeStatus(a, value),
                                  itemBuilder: (context) => [
                                    const PopupMenuItem(
                                      value: 'approved',
                                      child: Text('Set approved'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'pending',
                                      child: Text('Set pending'),
                                    ),
                                    const PopupMenuItem(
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
}
