import 'package:flutter/material.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'dart:ui' as ui;
import 'package:mnect_admin/data/models/song_request_upload.dart';
import 'package:mnect_admin/data/service/song_update_request_service.dart';

class SongUpdateRequestPage extends StatefulWidget {
  const SongUpdateRequestPage({super.key});

  @override
  State<SongUpdateRequestPage> createState() => _SongUpdateRequestPageState();
}

class _SongUpdateRequestPageState extends State<SongUpdateRequestPage> {
  late final SongUpdateRequestService _service;
  bool _processing = false;

  final ScrollController _hCtrl = ScrollController();
  final ScrollController _vCtrl = ScrollController();

  final Set<String> _registeredAudioViews = <String>{};

  String _audioViewType(String url) => 'audio_view_${url.hashCode}';

  void _ensureAudioViewRegistered(String url) {
    if (!kIsWeb) return;
    final viewType = _audioViewType(url);
    if (_registeredAudioViews.contains(viewType)) return;

    // ignore: undefined_prefixed_name
    ui.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final el = html.AudioElement()
        ..src = url
        ..controls = true
        ..preload = 'none'
        ..style.width = '240px'
        ..style.height = '32px';
      return el;
    });

    _registeredAudioViews.add(viewType);
  }

  Widget _audioPlayerCell(String? url) {
    if (url == null || url.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.white54));
    }

    if (!kIsWeb) {
      // fallback nếu sau này bạn chạy không phải web
      return _copyableUrl(url);
    }

    _ensureAudioViewRegistered(url);
    final viewType = _audioViewType(url);

    return SizedBox(
      width: 280,
      child: Row(
        children: [
          SizedBox(
            width: 240,
            height: 36,
            child: HtmlElementView(viewType: viewType),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied')),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _imageCell(String? url) {
    if (url == null || url.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.white54));
    }

    return SizedBox(
      width: 170,
      child: Row(
        children: [
          InkWell(
            onTap: () {
              showDialog(
                context: context,
                builder: (dctx) => Dialog(
                  child: InteractiveViewer(
                    child: Image.network(
                      url,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Failed to load image'),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.network(
                url,
                width: 54,
                height: 54,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 54,
                  height: 54,
                  color: Colors.white12,
                  alignment: Alignment.center,
                  child: const Icon(Icons.broken_image, size: 18),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied')),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _service = SongUpdateRequestService();
  }

  @override
  void dispose() {
    _hCtrl.dispose();
    _vCtrl.dispose();
    super.dispose();
  }

  Future<void> _approve(SongUpdateRequestModel r) async {
    if (_processing) return;
    setState(() => _processing = true);
    try {
      const adminUid = 'admin-demo'; // TODO lấy từ FirebaseAuth
      await _service.approve(request: r, adminUid: adminUid);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved')),
      );
    } catch (e, st) {
      debugPrint('❌ Approve error: $e');
      debugPrint('❌ Approve stack: $st');

      if (e is PlatformException) {
        debugPrint('🔥 PlatformException.code: ${e.code}');
        debugPrint('🔥 PlatformException.message: ${e.message}');
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Approve error: $e')),
      );
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _reject(SongUpdateRequestModel r) async {
    final reasonCtrl = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (dctx) => AlertDialog(
        title: const Text('Reject request'),
        content: TextField(
          controller: reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Reason (optional)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dctx, null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dctx, reasonCtrl.text.trim()),
            child: const Text('Reject'),
          ),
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
        reason: reason.isEmpty ? null : reason,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rejected')),
      );
    } catch (e, st) {
      debugPrint('❌ Reject error: $e');
      debugPrint('❌ Reject stack: $st');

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
            const Text(
              'Song Update Requests',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(width: 12),
            if (_processing)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 10),
        const Text(
          'Review full song metadata before approving/rejecting.',
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<List<SongUpdateRequestModel>>(
            stream: _service.streamPending(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              if (snapshot.hasError) {
                debugPrint('❌ StreamBuilder error: ${snapshot.error}');
                return Center(child: Text('Error: ${snapshot.error}'));
              }

              final requests = snapshot.data ?? [];
              if (requests.isEmpty) {
                return const Center(child: Text('No pending requests'));
              }
              return ScrollConfiguration(
                behavior: const MaterialScrollBehavior().copyWith(
                  dragDevices: {
                    PointerDeviceKind.touch,
                    PointerDeviceKind.mouse, // ✅ kéo bằng chuột
                    PointerDeviceKind.trackpad, // ✅ trackpad
                  },
                ),
                child: Scrollbar(
                  controller: _hCtrl,
                  thumbVisibility: true,
                  trackVisibility: true,
                  notificationPredicate: (n) =>
                      n.metrics.axis == Axis.horizontal,
                  child: SingleChildScrollView(
                    controller: _hCtrl,
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      // ✅ ép bảng rộng ra để chắc chắn có scroll ngang
                      constraints: const BoxConstraints(minWidth: 2200),
                      child: Scrollbar(
                        controller: _vCtrl,
                        thumbVisibility: true,
                        trackVisibility: false,
                        notificationPredicate: (n) =>
                            n.metrics.axis == Axis.vertical,
                        child: SingleChildScrollView(
                          controller: _vCtrl,
                          child: DataTable(
                            headingRowColor: MaterialStateProperty.resolveWith(
                              (states) => Colors.white12,
                            ),
                            columns: const [
                              DataColumn(
                                  label: SizedBox(
                                      width: 90, child: Text('Action'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 120, child: Text('Artist'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 160, child: Text('Requester'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 180, child: Text('Title'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 110, child: Text('Song type'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 120, child: Text('AlbumId'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 80, child: Text('Price'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 90, child: Text('Duration'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 110, child: Text('Teaser start'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 130,
                                      child: Text('Teaser duration'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 140, child: Text('Released'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 80, child: Text('Cover'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 260, child: Text('AudioUrl'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 260, child: Text('ImageUrl'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 170, child: Text('TargetSongId'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 170,
                                      child: Text('ApprovedSongId'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 180,
                                      child: Text('Reject reason'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 150, child: Text('CreatedAt'))),
                              DataColumn(
                                  label: SizedBox(
                                      width: 120, child: Text('Actions'))),
                            ],
                            rows: requests.map((r) {
                              return DataRow(
                                cells: [
                                  DataCell(_pill(r.action)),
                                  DataCell(SelectableText(r.artistId)),
                                  DataCell(SelectableText(r.requesterUserId)),
                                  DataCell(SizedBox(
                                      width: 180,
                                      child: Text(r.title ?? '-',
                                          softWrap: true))),
                                  DataCell(Text(r.songType ?? '-')),
                                  DataCell(SizedBox(
                                    width: 120,
                                    child: Text((r.albumId == null ||
                                            r.albumId!.isEmpty)
                                        ? '-'
                                        : r.albumId!),
                                  )),
                                  DataCell(Text(r.price?.toString() ?? '-')),
                                  DataCell(Text(r.duration?.toString() ?? '-')),
                                  DataCell(
                                      Text(r.teaserStart?.toString() ?? '-')),
                                  DataCell(Text(
                                      r.teaserDuration?.toString() ?? '-')),
                                  DataCell(Text(_fmtDate(r.releasedDate))),
                                  DataCell(_imageThumb(url: r.imageUrl)),
                                  // DataCell(_copyableUrl(r.audioUrl)),
                                  // DataCell(_copyableUrl(r.imageUrl)),
                                  DataCell(_audioPlayerCell(r.audioUrl)),
                                  DataCell(_imageCell(r.imageUrl)),
                                  DataCell(SizedBox(
                                      width: 170,
                                      child: Text(r.targetSongId ?? '-'))),
                                  DataCell(SizedBox(
                                      width: 170,
                                      child: Text(r.approvedSongId ?? '-'))),
                                  DataCell(SizedBox(
                                      width: 180,
                                      child: Text(r.rejectReason ?? '-'))),
                                  DataCell(Text(_fmtDate(r.createdAt))),
                                  DataCell(Row(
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
                                  )),
                                ],
                              );
                            }).toList(),
                          ),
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

  String _fmtDate(DateTime? dt) {
    if (dt == null) return '-';
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  Widget _imageThumb({required String? url}) {
    if (url == null || url.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.white54));
    }
    return InkWell(
      onTap: () {
        showDialog(
          context: context,
          builder: (dctx) => Dialog(
            child: InteractiveViewer(
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('Failed to load image'),
                ),
              ),
            ),
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.network(
          url,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            width: 48,
            height: 48,
            color: Colors.white12,
            alignment: Alignment.center,
            child: const Icon(Icons.broken_image, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _copyableUrl(String? url) {
    if (url == null || url.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.white54));
    }
    return SizedBox(
      width: 260,
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              url,
              maxLines: 1,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: 'Copy',
            icon: const Icon(Icons.copy, size: 18),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied')),
              );
            },
          ),
        ],
      ),
    );
  }
}
