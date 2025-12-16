import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mnect/common/helpers/is_dark.dart';
import 'package:mnect/presentation/artist/page/artist_page.dart';
import 'package:mnect/presentation/auth/pages/signin.dart';
import 'package:mnect/presentation/choose_mode/bloc/theme_cubit.dart';
import 'package:mnect/presentation/setting/request_artist_page.dart';
import 'package:mnect/presentation/song_player/bloc/song_player_cubit.dart';
import 'package:mnect/presentation/splash/pages/splash_then_route.dart';

// TODO: sửa lại import cho đúng với project của bạn
// import 'package:mnect/core/configs/theme/app_color.dart';
// import 'package:mnect/common/widgets/button/basic_app_button.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<DocumentSnapshot<Map<String, dynamic>>?> _loadUserDoc() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance.collection('users').doc(user.uid).get();
  }

  Future<void> _signOut(BuildContext context) async {
    await FirebaseAuth.instance.signOut();

    // Xoá toàn bộ stack và đưa về màn SignInPage
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => SignInPage(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = context.isDarkMode;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: false,
        elevation: 0,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseAuth.instance.currentUser == null
            ? const Stream.empty()
            : FirebaseFirestore.instance
                .collection('users')
                .doc(FirebaseAuth.instance.currentUser!.uid)
                .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(
              child: Text('Can\'t find this account'),
            );
          }

          final doc = snapshot.data!;
          final data = doc.data()!;
          final avatarUrl = data['avatarUrl'] as String?;
          final fullName =
              (data['fullname'] ?? data['displayName'] ?? '') as String?;
          final email = data['email'] as String? ?? '';
          final role = data['role'] as String? ?? 'user';
          final balance = (data['balance'] as num?)?.toInt() ?? 0;
          final artistId = data['artistId'] as String?;
      // body: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>?>(
      //   future: _loadUserDoc(),
      //   builder: (context, snapshot) {
      //     if (snapshot.connectionState == ConnectionState.waiting &&
      //         !snapshot.hasData) {
      //       return const Center(child: CircularProgressIndicator());
      //     }

      //     final doc = snapshot.data;
      //     if (doc == null || !doc.exists) {
      //       return const Center(
      //         child: Text('Can\'t find this account'),
      //       );
      //     }

      //     final data = doc.data()!;
      //     final avatarUrl = data['avatarUrl'] as String?;
      //     final fullName =
      //         (data['fullname'] ?? data['displayName'] ?? '') as String?;
      //     final email = data['email'] as String? ?? '';
      //     final role = data['role'] as String? ?? 'user';
      //     final balance = (data['balance'] as num?)?.toInt() ?? 0;

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Card thông tin user
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark ? Color(0xFF151515) : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.06),
                      ),
                    ),
                    child: Row(
                      children: [
                        // Avatar
                        ClipRRect(
                          borderRadius: BorderRadius.circular(999),
                          child: avatarUrl != null && avatarUrl.isNotEmpty
                              ? Image.network(
                                  avatarUrl,
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) {
                                    return Container(
                                      width: 60,
                                      height: 60,
                                      color: Colors.grey.shade800,
                                      child: const Icon(Icons.person,
                                          color: Colors.white),
                                    );
                                  },
                                )
                              : Container(
                                  width: 60,
                                  height: 60,
                                  color: Colors.grey.shade800,
                                  child: const Icon(
                                    Icons.person,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 16),
                        // Name + email + role
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                (fullName?.isNotEmpty ?? false)
                                    ? fullName!
                                    : 'Mnect user',
                                style: TextStyle(
                                  fontSize: 18,
                                  color: isDark ? Colors.white : Colors.black,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                email,
                                style: TextStyle(
                                  fontSize: 13,
                                  color:
                                      isDark ? Colors.white70 : Colors.black87,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _roleColor(role).withOpacity(0.15),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      role,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: _roleColor(role),
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Balance: $balance',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.white70
                                          : Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Account',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),

                  // Các item setting (sau này có thể thêm)
                  Card(
                    color: isDark ? Color(0xFF151515) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(Icons.person_outline),
                          title: const Text('Top up my balance'),
                          // subtitle:
                          //     const Text('Xem tên hiển thị, email, vai trò...'),
                          onTap: () {
                            // TODO: sau này có màn chi tiết profile
                            // Navigator.pushNamed(context, '/account-detail');
                          },
                        ),
                        const Divider(height: 1),
                        // ListTile(
                        //   leading: const Icon(Icons.lock_reset_outlined),
                        //   title: const Text('Request to be an Artist'),
                        //   // subtitle:
                        //   //     const Text(''),
                        //   onTap: () {
                        //     Navigator.of(context).push(
                        //       MaterialPageRoute(
                        //         builder: (_) => const RequestArtistPage(),
                        //       ),
                        //     );
                        //     // tuỳ flow của bạn, có thể mở dialog hướng dẫn
                        //   },
                        // ),
                        // CHỈ hiện nút gửi request khi chưa phải artist
                        if (role != 'artist') ...[
                          ListTile(
                            leading: const Icon(Icons.star_border_outlined),
                            title: const Text('Request to be an Artist'),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const RequestArtistPage(),
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                        ],
                        // Chỉ hiện "Your artist page" khi đã là artist và có artistId
                        if (role == 'artist' &&
                            artistId != null &&
                            artistId.isNotEmpty)
                          ListTile(
                            leading: const Icon(Icons.person_rounded),
                            title: const Text('Your artist page'),
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => ArtistProfilePage(
                                    artistId: artistId,
                                  ),
                                ),
                              );
                            },
                          ),
                        // const Divider(height: 1),
                        // ListTile(
                        //   leading: const Icon(Icons.person_rounded),
                        //   title: const Text('Your artist page'),
                        //   // subtitle:
                        //   //     const Text(''),
                        //   onTap: () {
                        //     Navigator.push(
                        //         context,
                        //         MaterialPageRoute(
                        //           builder: (context) => ArtistProfilePage(artistId: 'blackpink',)
                        //               // name: 'BLACKPINK',
                        //               // coverUrl:
                        //               //     'https://firebasestorage.googleapis.com/v0/b/mnect01.firebasestorage.app/o/covers%2Fartists%2Fblackpink_covers.jpg?alt=media',
                        //               // followers: 51234098),
                        //         ));
                        //   },
                        // ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  Text(
                    'Other',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    color: isDark ? Color(0xFF151515) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      children: [
                        BlocBuilder<ThemeCubit, ThemeMode>(
                          buildWhen: (prev, next) => prev != next,
                          builder: (context, mode) {
                            // Nếu mode = system, hiển thị theo brightness hiện tại để tránh lệch UI.
                            final bool isDarkMode = mode == ThemeMode.dark ||
                                (mode == ThemeMode.system &&
                                    Theme.of(context).brightness ==
                                        Brightness.dark);

                            return ListTile(
                              leading: Icon(
                                isDarkMode
                                    ? Icons.dark_mode_outlined
                                    : Icons.light_mode_outlined,
                              ),
                              title: const Text('Change mode'),
                              subtitle: Text(isDarkMode ? 'Dark' : 'Light'),
                              trailing: Switch.adaptive(
                                value: isDarkMode,
                                onChanged: (value) {
                                  context.read<ThemeCubit>().updateTheme(
                                        value
                                            ? ThemeMode.dark
                                            : ThemeMode.light,
                                      );
                                },
                              ),
                              onTap: () {
                                context.read<ThemeCubit>().updateTheme(
                                      isDarkMode
                                          ? ThemeMode.light
                                          : ThemeMode.dark,
                                    );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8,),

                  // Nút đăng xuất
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: colorScheme.errorContainer,
                        foregroundColor: colorScheme.onErrorContainer,
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: () => _confirmSignOut(context),
                      icon: const Icon(Icons.logout),
                      label: const Text(
                        'Sign out',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                  Center(
                    child: Text(
                      'Mnect • your private music dimension',
                      style: theme.textTheme.bodySmall?.copyWith(
                          color: isDark ? Colors.white54 : Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Color _roleColor(String role) {
    switch (role) {
      case 'admin':
        return const Color(0xFFFFC107);
      case 'artist':
        return const Color(0xFFFF0051);
      default:
        return const Color.fromARGB(232, 0, 255, 0);
    }
  }

  void _confirmSignOut(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogcontext) {
        return AlertDialog(
          title: const Text('Sign out'),
          content: const Text('Are you sure?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogcontext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                Navigator.of(dialogcontext).pop();
                // await _signOut(context);
                // context.read<SongPlayerCubit>().stop(); // nếu bạn có hàm stop
                // await FirebaseAuth.instance.signOut();
                // await FirebaseFirestore.instance.terminate();
                try {
                  context
                      .read<SongPlayerCubit>()
                      .stop(); // bạn tự implement hoặc dùng stop()
                } catch (_) {}
                await FirebaseAuth.instance.signOut();
                // if (!context.mounted) return;

                // Navigator.of(context).pushAndRemoveUntil(
                //   MaterialPageRoute(builder: (_) => const SplashThenRoute()),
                //   (_) => false,
                // );
              },
              child: const Text('Sign out'),
            ),
          ],
        );
      },
    );
  }
}
