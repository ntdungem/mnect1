import 'package:flutter/material.dart';
import 'package:mnect_admin/data/service/dashboard_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardService _service;
  late Future<DashboardCounts> _future;

  @override
  void initState() {
    super.initState();
    _service = DashboardService();
    _future = _service.loadCounts();
  }

  Future<void> _reload() async {
    setState(() {
      _future = _service.loadCounts();
    });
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
              'Dashboard',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              tooltip: 'Reload',
              icon: const Icon(Icons.refresh),
              onPressed: _reload,
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Quick overview of platform data and pending reviews.',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        // Body
        Expanded(
          child: FutureBuilder<DashboardCounts>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Error: ${snapshot.error}'),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _reload,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }

              final counts = snapshot.data;

              if (counts == null) {
                return const Center(
                  child: Text('No data'),
                );
              }

              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        _DashboardCard(
                          title: 'Artists',
                          value: counts.totalArtists.toString(),
                          subtitle: 'Pending: ${counts.pendingArtists}',
                          icon: Icons.person_outline,
                        ),
                        _DashboardCard(
                          title: 'Artist update requests',
                          value: counts.pendingArtistRequests.toString(),
                          subtitle: 'Waiting for review',
                          icon: Icons.edit_note_outlined,
                          highlight: counts.pendingArtistRequests > 0,
                        ),
                        _DashboardCard(
                          title: 'Albums',
                          value: counts.totalAlbums.toString(),
                          subtitle: 'Pending: ${counts.pendingAlbums}',
                          icon: Icons.album_outlined,
                        ),
                        _DashboardCard(
                          title: 'Songs',
                          value: counts.totalSongs.toString(),
                          subtitle: 'Pending: ${counts.pendingSongs}',
                          icon: Icons.music_note_outlined,
                        ),
                        _DashboardCard(
                          title: 'Users',
                          value: counts.totalUsers.toString(),
                          subtitle: 'Includes listeners & artists',
                          icon: Icons.people_outline,
                        ),
                        _DashboardCard(
                          title: 'User update requests',
                          value: counts.pendingUserRequests.toString(),
                          subtitle: 'Waiting for review',
                          icon: Icons.edit_note_outlined,
                          highlight: counts.pendingUserRequests > 0,
                        ),
                        _DashboardCard(
                          title: 'Playlists',
                          value: counts.totalPlaylists.toString(),
                          subtitle: 'System & user playlists',
                          icon: Icons.queue_music_outlined,
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),

                    // Sau này: thêm các block nhỏ: "Newest pending songs", "Newest albums"...
                    // Tạm thời để trống cho gọn.
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final bool highlight;

  const _DashboardCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final bgColor =
        highlight ? const Color(0xFF2A0915) : const Color(0xFF151515);

    return Container(
      width: 260,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highlight
              ? const Color(0xFFFF0051)
              : Colors.white.withOpacity(0.06),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          )
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Icon(
              icon,
              size: 22,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Colors.white70,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white54,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
