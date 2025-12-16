import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/artist_update_request.dart';
import 'package:mnect_admin/data/service/artist_update_request.dart';
import 'dart:js_util' as js_util;
class ArtistRequestsPage extends StatefulWidget {
  const ArtistRequestsPage({super.key});

  @override
  State<ArtistRequestsPage> createState() => _ArtistRequestsPageState();
}

class _ArtistRequestsPageState extends State<ArtistRequestsPage> {
  late final ArtistUpdateRequestService _service;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _service = ArtistUpdateRequestService();
  }



void logWebBoxedError(Object e) {
  if (!kIsWeb) return;

  try {
    final boxedError = js_util.getProperty(e, 'error');
    final boxedStack = js_util.getProperty(e, 'stack');
    debugPrint('🔥 Boxed error: $boxedError');
    debugPrint('🔥 Boxed stack: $boxedStack');
  } catch (_) {
    // không có field error/stack
  }
}

  Future<void> _approveRequest(ArtistUpdateRequestModel request) async {
    setState(() => _isProcessing = true);
    try {
      // TODO: lấy uid admin thật từ FirebaseAuth
      const adminUid = 'admin-demo';

      await _service.approveRequest(
        request: request,
        adminUid: adminUid,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Approved successfully')),
        );
      }
    } catch (e, st) {
      debugPrint('Approve failed (raw): $e');
      debugPrint('Dart stack: $st');

      // Firestore Flutter plugin lỗi chuẩn sẽ rơi vào đây
      if (e is FirebaseException) {
        debugPrint('🔥 FirebaseException.code: ${e.code}');
        debugPrint('🔥 FirebaseException.message: ${e.message}');
      }

      // Web boxed error
      logWebBoxedError(e as Object);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Approve error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _rejectRequest(ArtistUpdateRequestModel request) async {
    final reasonController = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Reject request'),
          content: TextField(
            controller: reasonController,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
            ),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(reasonController.text.trim());
              },
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    if (reason == null) return;

    setState(() => _isProcessing = true);
    try {
      const adminUid = 'admin-demo';

      await _service.rejectRequest(
        request: request,
        adminUid: adminUid,
        reason: reason.isEmpty ? null : reason,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rejected successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error rejecting: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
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
              'Artist Update Requests',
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
          'Review and approve/reject artist profile changes (avatar, cover, bio).',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        // Body: StreamBuilder + table
        Expanded(
          child: StreamBuilder<List<ArtistUpdateRequestModel>>(
            stream: _service.streamPendingRequests(),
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

              final requests = snapshot.data ?? [];

              if (requests.isEmpty) {
                return const Center(
                  child: Text('No pending requests'),
                );
              }

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minWidth: MediaQuery.of(context).size.width - 280),
                  child: DataTable(
                    headingRowColor: MaterialStateProperty.resolveWith(
                      (states) => Colors.white12,
                    ),
                    columns: const [
                      // DataColumn(label: Text('ID')),
                      DataColumn(label: Text('Artist ID')),
                      // DataColumn(label: Text('User ID')),
                      DataColumn(label: Text('New Name')),
                      DataColumn(label: Text('New Avatar')),
                      DataColumn(label: Text('New Cover')),
                      DataColumn(label: Text('New Bio')),
                      DataColumn(label: Text('Actions')),
                    ],
                    rows: requests
                        .map(
                          (r) => DataRow(
                            cells: [
                              // DataCell(Text(r.id)),
                              DataCell(Text(r.artistId)),
                              DataCell(
                                SizedBox(
                                  width: 100,
                                  child: Text(
                                    r.newName ?? '-',
                                    // maxLines: 3,
                                    // overflow: TextOverflow.ellipsis,
                                    softWrap: true,
                                  ),
                                ),
                              ),
                              // DataCell(Text(r.userId)),
                              // DataCell(
                              //   r.newAvatarUrl != null
                              //       ? Tooltip(
                              //           message: r.newAvatarUrl!,
                              //           child: const Text(
                              //             'Has value',
                              //             style: TextStyle(
                              //               color: Color(0xFFFF0051),
                              //             ),
                              //           ),
                              //         )
                              //       : const Text('-'),
                              // ),
                              DataCell(
                                _buildImageThumb(
                                  url: r.newAvatarUrl,
                                  placeholderText: 'No avatar',
                                ),
                              ),
                              // DataCell(
                              //   r.newCoversUrl != null
                              //       ? Tooltip(
                              //           message: r.newCoversUrl!,
                              //           child: const Text(
                              //             'Has value',
                              //             style: TextStyle(
                              //               color: Color(0xFFFF0051),
                              //             ),
                              //           ),
                              //         )
                              //       : const Text('-'),
                              // ),
                              DataCell(
                                _buildImageThumb(
                                  url: r.newCoversUrl,
                                  placeholderText: 'No cover',
                                ),
                              ),
                              DataCell(
                                SizedBox(
                                  width: 240,
                                  child: Text(
                                    r.newBio ?? '-',
                                    // maxLines: 3,
                                    // overflow: TextOverflow.ellipsis,
                                    softWrap: true,
                                  ),
                                ),
                              ),
                              // DataCell(
                              //   Text(
                              //     _formatDateTime(r.createdAt),
                              //   ),
                              // ),
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                          Icons.check_circle_outline),
                                      tooltip: 'Approve',
                                      onPressed: _isProcessing
                                          ? null
                                          : () => _approveRequest(r),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.cancel_outlined),
                                      tooltip: 'Reject',
                                      onPressed: _isProcessing
                                          ? null
                                          : () => _rejectRequest(r),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _formatDateTime(DateTime dt) {
    // format đơn giản: yyyy-MM-dd HH:mm
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }
  Widget _buildImageThumb({
    required String? url,
    required String placeholderText,
  }) {
    if (url == null || url.isEmpty) {
      return Text(
        placeholderText,
        style: const TextStyle(color: Colors.white54, fontSize: 12),
      );
    }

    return InkWell(
      onTap: () {
        // mở dialog xem ảnh to
        showDialog(
          context: context,
          builder: (context) {
            return Dialog(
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
            );
          },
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

}
