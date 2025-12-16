import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:mnect/data/models/channel/channel.dart';
import 'package:mnect/data/sources/channel/channel_firebase_service.dart';
import 'package:mnect/presentation/channel/page/channel_room_page.dart';


class ChannelHubPage extends StatelessWidget {
  const ChannelHubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final service = ChannelFirebaseService(FirebaseFirestore.instance);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Channels'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showCreateChannelSheet(context, service),
        label: const Text('Create'),
        icon: const Icon(Icons.wifi_tethering),
      ),
      body: StreamBuilder<List<ChannelModel>>(
        stream: service.watchLiveChannels(),
        builder: (context, snap) {
          final items = snap.data ?? const [];

          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (items.isEmpty) {
            return const Center(child: Text('No live channels'));
          }

          return ListView.separated(
            itemCount: items.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final ch = items[i];
              return ListTile(
                leading: const CircleAvatar(child: Icon(Icons.podcasts)),
                title: Text(ch.playlistTitle?.isNotEmpty == true
                    ? ch.playlistTitle!
                    : 'Live channel'),
                subtitle: Text(
                  '${ch.isPlaying ? "LIVE" : "PAUSED"} • host: ${ch.hostName ?? ch.hostUid}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChannelRoomPage(channelId: ch.id),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _showCreateChannelSheet(
    BuildContext context,
    ChannelFirebaseService service,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (uid.isEmpty) return;

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => _PlaylistPickerSheet(service: service, uid: uid),
    );
  }
}

class _PlaylistPickerSheet extends StatelessWidget {
  const _PlaylistPickerSheet({
    required this.service,
    required this.uid,
  });

  final ChannelFirebaseService service;
  final String uid;

  @override
  Widget build(BuildContext context) {
    final db = FirebaseFirestore.instance;

    return SafeArea(
      child: StreamBuilder<QuerySnapshot>(
        stream: db
            .collection('playlists')
            .where('ownerId', isEqualTo: uid)
            .snapshots(),
        builder: (context, snap) {
          final docs = snap.data?.docs ?? const [];

          if (snap.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 320,
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (docs.isEmpty) {
            return const SizedBox(
              height: 220,
              child: Center(child: Text('You have no playlists')),
            );
          }

          return SizedBox(
            height: 420,
            child: ListView.builder(
              itemCount: docs.length,
              itemBuilder: (context, i) {
                final d = docs[i];
                final data = d.data() as Map<String, dynamic>? ?? {};
                final title = (data['title'] ?? 'Playlist') as String;
                final songIds = (data['songIds'] as List<dynamic>? ?? [])
                    .map((e) => e.toString())
                    .toList();

                return ListTile(
                  title: Text(title),
                  subtitle: Text('${songIds.length} songs'),
                  enabled: songIds.isNotEmpty,
                  onTap: songIds.isEmpty
                      ? null
                      : () async {
                          final channelId =
                              await service.createChannelFromPlaylist(
                            playlistId: d.id,
                            playlistTitle: title,
                            songIds: songIds,
                          );

                          if (context.mounted) {
                            Navigator.pop(context);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ChannelRoomPage(channelId: channelId),
                              ),
                            );
                          }
                        },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
