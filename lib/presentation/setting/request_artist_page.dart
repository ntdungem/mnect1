import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/core/configs/theme/app_color.dart';

class RequestArtistPage extends StatefulWidget {
  const RequestArtistPage({super.key});

  @override
  State<RequestArtistPage> createState() => _RequestArtistPageState();
}

class _RequestArtistPageState extends State<RequestArtistPage> {
  final _bioController = TextEditingController();
  File? _coverImageFile;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _pickCoverImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() {
        _coverImageFile = File(picked.path);
      });
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must sign in first!')),
      );
      return;
    }

    final bio = _bioController.text.trim();
    if (bio.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter artist\'s bio')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final firestore = FirebaseFirestore.instance;

// 1) Lấy thông tin user để kiểm tra role & dùng snapshot
      final userDoc = await firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data() ?? {};

      final String userRole = (userData['role'] as String?) ?? 'user';

      // Nếu đã là artist => không cho gửi request nữa
      if (userRole == 'artist') {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your account is already an artist. You can’t send a new request.',
            ),
          ),
        );
        return;
      }

      // Kiểm tra xem đã có request pending chưa
      final existingPending = await firestore
          .collection('userUpdateRequests')
          .where('userId', isEqualTo: user.uid)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();

      if (existingPending.docs.isNotEmpty) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your request has been waiting for approval'),
          ),
        );
        return;
      }

      // Upload cover (nếu có)
      String? coverUrl;
      if (_coverImageFile != null) {
        final storageRef = FirebaseStorage.instance
            .ref()
            .child('artists_request_covers')
            .child('${user.uid}.jpg');

        await storageRef.putFile(_coverImageFile!);
        coverUrl = await storageRef.getDownloadURL();
      }

      // final userDoc = await firestore.collection('users').doc(user.uid).get();
      // final userData = userDoc.data() ?? {};

      final String artistNameSnapshot = (userData['fullname'] ??
          userData['displayName'] ??
          user.displayName ??
          user.email ??
          'Mnect user') as String;

      final String artistAvatarSnapshot =
          (userData['avatarUrl'] as String?) ?? '';


      await firestore.collection('userUpdateRequests').add({
        'userId': user.uid,
        'currentRole': 'user',
        'newRole': 'artist',
        // avatar sẽ lấy từ users nên để trống
         // snapshot cho admin hiển thị
        'artistName': artistNameSnapshot,
        'artistAvatarUrl': artistAvatarSnapshot,
        'artistCoversUrl': coverUrl ?? '',
        'artistsBio': bio,
        'status': 'pending',
        'rejectReason': null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Your request has been sending, please wait!')),
      );
    } catch (e) {
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sending error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = context.isDarkMode;
    final textColor = isDark ? Colors.white : Colors.black;

    final currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Request to be an artist'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : _submit,
            child: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Send'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Preview tên + avatar sẽ dùng từ user
            if (currentUser != null)
              FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance
                    .collection('users')
                    .doc(currentUser.uid)
                    .get(),
                builder: (context, snapshot) {
                  final userData = snapshot.data?.data() ?? {};
                  final fullname = (userData['fullname'] ??
                      userData['displayName'] ??
                      currentUser.email ??
                      'Mnect user') as String;
                  final avatarUrl = (userData['avatarUrl'] as String?) ?? '';

                  return Row(
                    children: [
                      _buildUserAvatarPreview(avatarUrl),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          fullname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),

            // --------- THÔNG TIN REQUEST GẦN NHẤT ----------
            if (currentUser != null)
              FutureBuilder<QuerySnapshot<Map<String, dynamic>>>(
                future: FirebaseFirestore.instance
                    .collection('userUpdateRequests')
                    .where('userId', isEqualTo: currentUser.uid)
                    .orderBy('createdAt', descending: true)
                    .limit(1)
                    .get(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SizedBox.shrink();
                  }

                  if (!snapshot.hasData ||
                      snapshot.data == null ||
                      snapshot.data!.docs.isEmpty) {
                    return const SizedBox.shrink();
                  }

                  final doc = snapshot.data!.docs.first;
                  final data = doc.data();
                  final status = (data['status'] as String?) ?? 'pending';
                  final rejectReason = data['rejectReason'] as String?;
                  final createdAt = (data['createdAt'] as Timestamp?)?.toDate();

                  String statusText;
                  Color statusColor;
                  String? extraText;

                  switch (status) {
                    case 'approved':
                      statusText = 'Approved';
                      statusColor = Colors.greenAccent.shade400;
                      extraText = 'Your account has been upgraded to artist.';
                      break;
                    case 'rejected':
                      statusText = 'Rejected';
                      statusColor = Colors.redAccent.shade200;
                      extraText =
                          rejectReason != null && rejectReason.trim().isNotEmpty
                              ? 'Reason: $rejectReason'
                              : 'Your previous request was rejected.';
                      break;
                    default:
                      statusText = 'Pending';
                      statusColor = Colors.orangeAccent.shade200;
                      extraText =
                          'Your request is being reviewed. You can’t send another request until it is processed.';
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.04)
                          : Colors.black.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          margin: const EdgeInsets.only(top: 4, right: 8),
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Latest request: $statusText',
                                    style: TextStyle(
                                      color: statusColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (createdAt != null) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '(${createdAt.year.toString().padLeft(4, '0')}-'
                                      '${createdAt.month.toString().padLeft(2, '0')}-'
                                      '${createdAt.day.toString().padLeft(2, '0')} '
                                      '${createdAt.hour.toString().padLeft(2, '0')}:'
                                      '${createdAt.minute.toString().padLeft(2, '0')})',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark
                                            ? Colors.white60
                                            : Colors.black54,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              if (extraText != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  extraText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? Colors.white70
                                        : Colors.black87,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

            const SizedBox(height: 24),
            Text(
              'Artist bio',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _bioController,
              maxLines: 5,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Short introduction, ...',
              ),
            ),

            const SizedBox(height: 24),
            Text(
              'Artist cover image',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickCoverImage,
              child: Container(
                height: 160,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade900 : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color:
                        isDark ? Colors.white24 : Colors.black.withOpacity(0.1),
                  ),
                ),
                child: _coverImageFile == null
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.add_photo_alternate_outlined),
                          const SizedBox(height: 8),
                          Text(
                            'Tap to choose cover image (optional)',
                            style: TextStyle(
                              color: isDark
                                  ? Colors.white70
                                  : Colors.black.withOpacity(0.7),
                            ),
                          ),
                        ],
                      )
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(
                          _coverImageFile!,
                          fit: BoxFit.cover,
                          width: double.infinity,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 24),

            Text(
              'Note: Your avatar name and artist will always be synced with the account user.\n'
              'When you change it on your profile or artist page, it will change in both places.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserAvatarPreview(String avatarUrl) {
    final placeholder = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.grey.shade800,
      ),
      alignment: Alignment.center,
      child: const Icon(
        Icons.person_rounded,
        size: 28,
        color: Colors.white70,
      ),
    );

    if (avatarUrl.isEmpty) {
      return ClipOval(child: placeholder);
    }

    return ClipOval(
      child: Image.network(
        avatarUrl,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
    );
  }
}
