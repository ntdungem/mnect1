import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mnect_admin/data/models/album_request_upload_model.dart';
import 'package:mnect_admin/data/service/album_update_request.dart';
import 'package:mnect_admin/presentation/pages/album/album_track_dialog.dart';

class AlbumUpdateRequestPage extends StatefulWidget {
  const AlbumUpdateRequestPage({super.key});

  @override
  State<AlbumUpdateRequestPage> createState() => _AlbumUpdateRequestPageState();
}

class _AlbumUpdateRequestPageState extends State<AlbumUpdateRequestPage> {
  late final AlbumUpdateRequestService _service;
  bool _processing = false;

  final _hCtrl = ScrollController();
  final _vCtrl = ScrollController();

  @override
  void initState() {
    super.initState();
    _service = AlbumUpdateRequestService();
  }

  @override
  void dispose() {
    _hCtrl.dispose();
    _vCtrl.dispose();
    super.dispose();
  }

  Future<void> _approve(AlbumUpdateRequestModel r) async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      const adminUid = 'admin-demo'; // TODO FirebaseAuth
      await _service.approve(request: r, adminUid: adminUid);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved')),
      );
    } catch (e, st) {
      debugPrint('Approve error: $e');
      debugPrint('$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approve error: $e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _reject(AlbumUpdateRequestModel r) async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String?>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Reject request'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Reason (optional)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dctx, null),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(dctx, ctrl.text.trim()),
              child: const Text('Reject')),
        ],
      ),
    );
    if (reason == null) return;

    if (_processing) return;
    setState(() => _processing = true);
    try {
      const adminUid = 'admin-demo';
      await _service.reject(
          request: r,
          adminUid: adminUid,
          reason: reason.isEmpty ? null : reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rejected')),
      );
    } catch (e, st) {
      debugPrint('Reject error: $e');
      debugPrint('$st');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reject error: $e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Album Update Requests',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(width: 12),
            if (_processing)
              const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
            'Approve album will create album doc + many song docs (album-track).',
            style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<List<AlbumUpdateRequestModel>>(
            stream: _service.streamPending(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                debugPrint('Album stream error: ${snapshot.error}');
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final list = snapshot.data ?? [];
              if (list.isEmpty)
                return const Center(child: Text('No pending requests'));

              return Scrollbar(
                controller: _vCtrl,
                thumbVisibility: true,
                child: SingleChildScrollView(
                  controller: _vCtrl,
                  child: Scrollbar(
                    controller: _hCtrl,
                    thumbVisibility: true,
                    notificationPredicate: (n) =>
                        n.metrics.axis == Axis.horizontal,
                    child: SingleChildScrollView(
                      controller: _hCtrl,
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 1800),
                        child: DataTable(
                          headingRowColor: MaterialStateProperty.resolveWith(
                              (_) => Colors.white12),
                          columns: const [
                            DataColumn(label: Text('Action')),
                            DataColumn(label: Text('Artist')),
                            DataColumn(label: Text('Requester')),
                            DataColumn(label: Text('Title')),
                            DataColumn(label: Text('Release')),
                            DataColumn(label: Text('Cover')),
                            DataColumn(label: Text('Tracks')),
                            DataColumn(label: Text('TargetAlbumId')),
                            DataColumn(label: Text('CreatedAt')),
                            DataColumn(label: Text('Actions')),
                          ],
                          rows: list.map((r) {
                            final isCreate = r.action == 'create';
                            return DataRow(
                              cells: [
                                DataCell(_pill(r.action)),
                                DataCell(SelectableText(r.artistId)),
                                DataCell(SelectableText(r.requesterUserId)),
                                DataCell(SizedBox(
                                    width: 180,
                                    child:
                                        Text(r.title ?? '-', softWrap: true))),
                                DataCell(Text(_fmt(r.releaseDate))),
                                DataCell(_imageThumb(url: r.coverUrl)),
                                DataCell(
                                  isCreate
                                      ? _tracksButton(r)
                                      : const Text('-',
                                          style:
                                              TextStyle(color: Colors.white54)),
                                ),
                                DataCell(SizedBox(
                                    width: 180,
                                    child: Text(
                                        r.targetAlbumId?.isNotEmpty == true
                                            ? r.targetAlbumId!
                                            : '-'))),
                                DataCell(Text(_fmt(r.createdAt))),
                                DataCell(
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Approve',
                                        onPressed: _processing
                                            ? null
                                            : () => _approve(r),
                                        icon: const Icon(
                                            Icons.check_circle_outline),
                                      ),
                                      IconButton(
                                        tooltip: 'Reject',
                                        onPressed: _processing
                                            ? null
                                            : () => _reject(r),
                                        icon: const Icon(Icons.cancel_outlined),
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
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _pill(String text) {
    final isCreate = text == 'create';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isCreate
            ? Colors.green.withOpacity(0.15)
            : Colors.red.withOpacity(0.15),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isCreate
              ? Colors.greenAccent.withOpacity(0.6)
              : Colors.redAccent.withOpacity(0.6),
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: isCreate ? Colors.greenAccent : Colors.redAccent,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  String _fmt(DateTime? dt) {
    if (dt == null) return '-';
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _imageThumb({required String? url}) {
    if (url == null || url.isEmpty)
      return const Text('-', style: TextStyle(color: Colors.white54));
    return InkWell(
      onTap: () => showDialog(
        context: context,
        builder: (_) => Dialog(
          child: InteractiveViewer(
            child: Image.network(url, fit: BoxFit.contain),
          ),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 56,
            height: 56,
            color: Colors.white12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _tracksButton(AlbumUpdateRequestModel r) {
    return OutlinedButton.icon(
      onPressed: () {
        showAlbumTracksDialog(
          context,
          tracks: r.tracks
              .map((t) => TrackPreview(
                    title: t.title,
                    audioUrl: t.audioUrl,
                    duration: t.duration,
                    teaserStart: t.teaserStart,
                    teaserDuration: t.teaserDuration,
                    price: t.price,
                    artistIds: t.artistIds, // hoặc artistNames nếu có
                    // artistNames: t.artistNames,
                  ))
              .toList(),
        );
        // showDialog(
        //   context: context,
        //   builder: (context) => AlertDialog(
        //     title: Text('Tracks (${r.tracks.length})'),
        //     content: SizedBox(
        //       width: 720,
        //       child: ListView.separated(
        //         shrinkWrap: true,
        //         itemCount: r.tracks.length,
        //         separatorBuilder: (_, __) => const Divider(height: 1),
        //         itemBuilder: (_, i) {
        //           final t = r.tracks[i];
        //           return ListTile(
        //             title: Text(t.title),
        //             subtitle: Text(
        //                 'duration: ${t.duration}s | teaser: ${t.teaserStart}-${t.teaserStart + t.teaserDuration}s | price: ${t.price ?? 0}'),
        //             trailing: IconButton(
        //               tooltip: 'Copy audioUrl',
        //               icon: const Icon(Icons.copy, size: 18),
        //               onPressed: () async {
        //                 await Clipboard.setData(
        //                     ClipboardData(text: t.audioUrl));
        //                 if (!mounted) return;
        //                 ScaffoldMessenger.of(context).showSnackBar(
        //                     const SnackBar(content: Text('Copied')));
        //               },
        //             ),
        //           );
        //         },
        //       ),
        //     ),
        //     actions: [
        //       TextButton(
        //           onPressed: () => Navigator.of(context).pop(),
        //           child: const Text('Close')),
        //     ],
        //   ),
        // );
      },
      icon: const Icon(Icons.list_alt),
      label: Text('View (${r.tracks.length})'),
    );
  }
}
