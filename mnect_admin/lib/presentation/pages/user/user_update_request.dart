import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/user_update_request.dart';
import 'package:mnect_admin/data/service/user_update_request.dart';

class UserRequestsPage extends StatefulWidget {
  const UserRequestsPage({super.key});

  @override
  State<UserRequestsPage> createState() => _UserRequestsPageState();
}

class _UserRequestsPageState extends State<UserRequestsPage> {
  late final UserUpdateRequestService _service;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _service = UserUpdateRequestService();
  }

  Future<void> _approveUpgrade(UserUpdateRequestModel req) async {
    setState(() => _isProcessing = true);
    try {
      await _service.approveUpgradeToArtist(req);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Approved upgrade to artist')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _rejectRequest(UserUpdateRequestModel req) async {
    final controller = TextEditingController();

    final reason = await showDialog<String?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Reject request'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Reason (optional)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(context).pop(controller.text.trim()),
              child: const Text('Reject'),
            ),
          ],
        );
      },
    );

    if (reason == null) return;

    setState(() => _isProcessing = true);
    try {
      await _service.rejectRequest(req, reason: reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request rejected')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '-';
    return '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'User Requests',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 12),
            if (_isProcessing)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Review and approve/deny user upgrade-to-artist requests.',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),
        Expanded(
          child: StreamBuilder<List<UserUpdateRequestModel>>(
            stream: _service.streamUpgradeArtistRequests(
              statusFilter: 'pending',
            ),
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
                  child: Text('No pending upgrade-artist requests'),
                );
              }

              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  columnSpacing: 32,
                  headingRowColor: MaterialStateProperty.resolveWith(
                    (states) => Colors.white12,
                  ),
                  dataRowMinHeight: 56,
                  dataRowMaxHeight: 260,
                  // border: TableBorder(
                  //   horizontalInside: const BorderSide(
                  //     color: Colors.white24,
                  //     width: 0.5,
                  //   ),
                  //   verticalInside: const BorderSide(
                  //     color: Colors.white24,
                  //     width: 0.5,
                  //   ),
                  // ),
                  columns: const [
                    DataColumn(
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Artist'),
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('User ID'),
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Created at'),
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Align(
                        alignment: Alignment.center,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Covers'),
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Bio'),
                        ),
                      ),
                    ),
                    DataColumn(
                      label: Align(
                        alignment: Alignment.center,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Text('Actions'),
                        ),
                      ),
                    ),
                  ],
                  rows: requests.map((r) {
                    final bio = r.artistsBio.isNotEmpty ? r.artistsBio : '-';
                    final hasCover = r.artistCoversUrl != null &&
                        r.artistCoversUrl!.isNotEmpty;

                    return DataRow(
                      cells: [
                        // ARTIST
                        DataCell(
                          Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: Colors.white10,
                                    backgroundImage:
                                        r.artistAvatarUrl.isNotEmpty
                                            ? NetworkImage(r.artistAvatarUrl)
                                            : null,
                                    child: r.artistAvatarUrl.isEmpty
                                        ? const Icon(
                                            Icons.person,
                                            size: 18,
                                            color: Colors.white70,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: const [
                                        Text(
                                          'Upgrade to artist',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        SizedBox(height: 2),
                                        Text(
                                          'user → artist',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // USER ID
                        DataCell(
                          Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: SizedBox(
                                width: 200, // cố định một chút để dễ đọc
                                child: Text(
                                  r.userId,
                                  softWrap: true,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // CREATED AT
                        DataCell(
                          Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: Text(_formatDate(r.createdAt)),
                            ),
                          ),
                        ),

                        // COVERS
                        DataCell(
                          Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: hasCover
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Image.network(
                                        r.artistCoversUrl!,
                                        width: 72,
                                        height: 40,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
                                          Icons.broken_image_outlined,
                                        ),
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
                          ),
                        ),

                        // BIO
                        DataCell(
                          Align(
                            alignment: Alignment.topLeft,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: SizedBox(
                                width: 200,
                                child: Text(
                                  bio,
                                  softWrap: true,
                                ),
                              ),
                            ),
                          ),
                        ),

                        // ACTIONS
                        DataCell(
                          Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                    ),
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _approveUpgrade(r),
                                    child: const Text(
                                      'Approve',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                    ),
                                    onPressed: _isProcessing
                                        ? null
                                        : () => _rejectRequest(r),
                                    child: const Text(
                                      'Reject',
                                      style: TextStyle(fontSize: 13),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
