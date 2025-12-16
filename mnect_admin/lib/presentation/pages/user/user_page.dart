import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mnect_admin/data/models/user_model.dart';
import 'package:mnect_admin/data/service/user_service.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  late final UserService _service;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _service = UserService();
  }

  // Future<void> _changeRole(AppUserModel user, String role) async {
  //   setState(() => _isProcessing = true);
  //   try {
  //     await _service.updateRole(userId: user.id, role: role);
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text('Updated role to $role')),
  //       );
  //     }
  //   } catch (e) {
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text('Error updating role: $e')),
  //       );
  //     }
  //   } finally {
  //     if (mounted) setState(() => _isProcessing = false);
  //   }
  // }
  /// Đổi role với logic:
  /// - user -> artist: bắt buộc chọn artistId (bằng dropdown)
  /// - artist -> user/admin: hỏi có clear artistId không
  Future<void> _changeRole(AppUserModel user, String newRole) async {
    if (newRole == user.role) return;

    String? targetArtistId = user.artistId;

    // 1. user -> artist: bắt buộc phải có artistId
    if (newRole == 'artist' &&
        (targetArtistId == null || targetArtistId.isEmpty)) {
      final selectedId = await _selectArtistId(
        initialArtistId: null,
      );

      if (selectedId == null || selectedId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Artist role requires a valid artist.'),
          ),
        );
        return;
      }

      targetArtistId = selectedId;
    }

    // 2. artist -> user/admin: hỏi có clear artistId không
    if (user.role == 'artist' && newRole != 'artist' && user.artistId != null) {
      final shouldClear = await showDialog<bool?>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Remove artist link?'),
            content: Text(
              'This user is currently linked to artist "${user.artistId}".\n'
              'Do you also want to clear artistId when changing role to "$newRole"?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Keep link'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Clear artistId'),
              ),
            ],
          );
        },
      );

      if (shouldClear == null) {
        return;
      }

      if (shouldClear) {
        targetArtistId = null;
      }
    }

    // 3. Ghi Firestore
    setState(() => _isProcessing = true);
    try {
      await _service.updateRoleAndArtistLink(
        userId: user.id,
        role: newRole,
        artistId: targetArtistId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Updated role to $newRole')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating role: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  /// Dialog chọn artistId bằng dropdown
  /// Trả về:
  ///  - id artist được chọn
  ///  - '' nếu chọn "None" / clear
  ///  - null nếu cancel
  Future<String?> _selectArtistId({String? initialArtistId}) async {
    String? selectedId = initialArtistId;

    return showDialog<String?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Select artist'),
          content: SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (context, setStateDialog) {
                return FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  future: FirebaseFirestore.instance
                      .collection('artists')
                      .orderBy('name')
                      .get(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Center(
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }

                    if (snapshot.hasError) {
                      return Text('Error: ${snapshot.error}');
                    }

                    final docs = snapshot.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Text(
                        'No artists found. Please create an artist first.',
                        style: TextStyle(fontSize: 13),
                      );
                    }

                    final items = [
                      const DropdownMenuItem<String>(
                        value: '',
                        child: Text('None (clear artistId)'),
                      ),
                      ...docs.map(
                        (d) => DropdownMenuItem<String>(
                          value: d.id,
                          child: Text(
                            '${d.data()['name'] ?? d.id}  (id: ${d.id})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ];

                    // Nếu selectedId hiện tại không có trong list -> default về None
                    final allIds = items.map((e) => e.value).toList();
                    if (!allIds.contains(selectedId)) {
                      selectedId = '';
                    }

                    return DropdownButtonFormField<String>(
                      value: selectedId,
                      items: items,
                      decoration: const InputDecoration(
                        labelText: 'Artist',
                      ),
                      onChanged: (value) {
                        setStateDialog(() {
                          selectedId = value;
                        });
                      },
                    );
                  },
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(context).pop(selectedId ?? '');
              },
              child: const Text('Select'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _editArtistId(AppUserModel user) async {
    final controller = TextEditingController(text: user.artistId ?? '');

    final newArtistId = await showDialog<String?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Edit artistId for ${user.email}'),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(
              labelText: 'Artist ID (empty to clear)',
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newArtistId == null) return;

    setState(() => _isProcessing = true);
    try {
      await _service.updateRoleAndArtistLink(
        userId: user.id,
        role: user.role,
        artistId: newArtistId.isEmpty ? null : newArtistId,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('artistId updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating artistId: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }


  // Future<void> _toggleBan(AppUserModel user) async {
  //   final newStatus = !user.isBanned;
  //   setState(() => _isProcessing = true);
  //   try {
  //     await _service.updateBanStatus(
  //       userId: user.id,
  //       isBanned: newStatus,
  //     );
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(
  //           content: Text(
  //             newStatus ? 'User banned' : 'User unbanned',
  //           ),
  //         ),
  //       );
  //     }
  //   } catch (e) {
  //     if (mounted) {
  //       ScaffoldMessenger.of(context).showSnackBar(
  //         SnackBar(content: Text('Error updating ban: $e')),
  //       );
  //     }
  //   } finally {
  //     if (mounted) setState(() => _isProcessing = false);
  //   }
  // }

  Future<void> _editBalance(AppUserModel user) async {
    final controller = TextEditingController(text: user.balance.toString());

    final newBalanceStr = await showDialog<String?>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('Edit balance for ${user.displayName ?? user.email}'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Balance',
              helperText: 'Unit: app currency',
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
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (newBalanceStr == null) return;

    final value = int.tryParse(newBalanceStr);
    if (value == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Invalid number')),
        );
      }
      return;
    }

    setState(() => _isProcessing = true);
    try {
      await _service.updateBalance(
        userId: user.id,
        newBalance: value,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Balance updated')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error updating balance: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return const Color(0xFFFFC107);
      case 'artist':
        return const Color(0xFF4CAF50);
      default:
        return Colors.white;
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
              'Users',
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
          'Manage users (role, balance, ban/unban, profile).',
          style: TextStyle(fontSize: 14, color: Colors.white70),
        ),
        const SizedBox(height: 24),

        Expanded(
          child: StreamBuilder<List<AppUserModel>>(
            stream: _service.streamUsers(),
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

              final users = snapshot.data ?? [];

              if (users.isEmpty) {
                return const Center(
                  child: Text('No users'),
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
                          DataColumn(label: Text('Avatar')), // 1
                          DataColumn(label: Text('Name')), // 2
                          DataColumn(label: Text('Email')), // 3
                          DataColumn(label: Text('Role')),
                          DataColumn(label: Text('Artist ID')), // 5 (MỚI) // 4
                          DataColumn(label: Text('Balance')), // 5
                          // DataColumn(label: Text('Banned')), // 6
                          DataColumn(label: Text('Actions')), // 7
                        ],
                        rows: users.map((u) {
                          return DataRow(
                            cells: [
                              // 1 - Avatar
                              DataCell(
                                (u.avatarUrl != null && u.avatarUrl!.isNotEmpty)
                                    ? ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: Image.network(
                                          u.avatarUrl!,
                                          width: 40,
                                          height: 40,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(Icons.person_outline),
                                        ),
                                      )
                                    : const Icon(Icons.person_outline),
                              ),

                              // 2 - Name
                              DataCell(
                                SizedBox(
                                  width: 160,
                                  child: Text(
                                    u.displayName ?? '-',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),

                              // 3 - Email
                              DataCell(
                                SizedBox(
                                  width: 200,
                                  child: Text(
                                    u.email,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                              ),

                              // 4 - Role
                              DataCell(
                                Text(
                                  u.role,
                                  style: TextStyle(
                                    color: _roleColor(u.role),
                                  ),
                                ),
                              ),
                              // 5 - Artist ID (MỚI)
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 140,
                                    child: Text(
                                      u.artistId ?? '-',
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Edit artistId',
                                    icon: const Icon(Icons.link, size: 18),
                                    onPressed: () => _editArtistId(u),
                                  ),
                                ],
                              ),
                            ),

                              // 5 - Balance
                              DataCell(
                                Text(u.balance.toString()),
                              ),

                              // 6 - Banned
                              // DataCell(
                              //   Text(
                              //     u.isBanned ? 'Yes' : 'No',
                              //     style: TextStyle(
                              //       color: u.isBanned
                              //           ? Colors.redAccent
                              //           : Colors.white,
                              //     ),
                              //   ),
                              // ),

                              // 7 - Actions
                              DataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // đổi role
                                    PopupMenuButton<String>(
                                      tooltip: 'Change role',
                                      onSelected: (value) =>
                                          _changeRole(u, value),
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'user',
                                          child: Text('Set role: user'),
                                        ),
                                        PopupMenuItem(
                                          value: 'artist',
                                          child: Text('Set role: artist'),
                                        ),
                                        PopupMenuItem(
                                          value: 'admin',
                                          child: Text('Set role: admin'),
                                        ),
                                      ],
                                      child: const Icon(
                                        Icons.badge_outlined,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 8),

                                    // edit balance
                                    IconButton(
                                      tooltip: 'Edit balance',
                                      icon: const Icon(
                                          Icons.account_balance_wallet),
                                      onPressed: () => _editBalance(u),
                                    ),

                                    // ban / unban
                                    // IconButton(
                                    //   tooltip: u.isBanned
                                    //       ? 'Unban user'
                                    //       : 'Ban user',
                                    //   icon: Icon(
                                    //     u.isBanned
                                    //         ? Icons.lock_open
                                    //         : Icons.lock_outline,
                                    //   ),
                                    //   onPressed: () => _toggleBan(u),
                                    // ),
                                  ],
                                ),
                              ),
                            ],
                          );
                        }).toList(),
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
