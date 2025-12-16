import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdminShell extends StatelessWidget {
  final Widget child;

  const AdminShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final currentLocation = GoRouterState.of(context).uri.toString();

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          Container(
            width: 240,
            color: const Color(0xFF111111),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 24),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.0),
                  child: Text(
                    'Mnect Admin',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _SidebarItem(
                  label: 'Dashboard',
                  icon: Icons.dashboard_outlined,
                  selected: currentLocation == '/',
                  onTap: () => context.go('/'),
                ),
                _SidebarItem(
                  label: 'Users',
                  icon: Icons.people_alt_outlined,
                  selected: currentLocation.startsWith('/users'),
                  onTap: () => context.go('/users'),
                ),
                _SidebarItem(
                  label: 'User Requests',
                  icon: Icons.manage_accounts_outlined,
                  selected: currentLocation.startsWith('/user-requests'),
                  onTap: () => context.go('/user-requests'),
                ),

                _SidebarItem(
                  label: 'Artists',
                  icon: Icons.person_outline,
                  selected: currentLocation.startsWith('/artists'),
                  onTap: () => context.go('/artists'),
                ),
                _SidebarItem(
                  label: 'Artist Requests',
                  icon: Icons.edit_note_outlined,
                  selected: currentLocation.startsWith('/artist-requests'),
                  onTap: () => context.go('/artist-requests'),
                ),
                _SidebarItem(
                  label: 'Albums',
                  icon: Icons.album_outlined,
                  selected: currentLocation.startsWith('/albums'),
                  onTap: () => context.go('/albums'),
                ),
                _SidebarItem(
                  label: 'Album Request',
                  icon: Icons.album_outlined,
                  selected: currentLocation.startsWith('/album-update-request'),
                  onTap: () => context.go('/album-update-request'),
                ),
                _SidebarItem(
                  label: 'Songs',
                  icon: Icons.music_note_outlined,
                  selected: currentLocation.startsWith('/songs'),
                  onTap: () => context.go('/songs'),
                ),
                _SidebarItem(
                  label: 'Song Request',
                  icon: Icons.music_note_outlined,
                  selected: currentLocation.startsWith('/song-update-request'),
                  onTap: () => context.go('/song-update-request'),
                ),

                // TODO: Albums, Songs, Playlists, Users...
                const Spacer(),
                _SidebarItem(
                  label: 'Logout',
                  icon: Icons.logout,
                  selected: false,
                  onTap: () async {
                      await FirebaseAuth.instance.signOut();
                      if (context.mounted) {
                        context.go('/login');
                      }
                  },
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),

          // Content
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  alignment: Alignment.centerLeft,
                  decoration: BoxDecoration(
                    color: const Color(0xFF181818),
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withOpacity(0.05),
                      ),
                    ),
                  ),
                  child: const Text(
                    'Admin Panel',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    color: const Color(0xFF060606),
                    padding: const EdgeInsets.all(24),
                    child: child,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color =
        selected ? const Color(0xFFFF0051) : Colors.white.withOpacity(0.75);

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        color: selected ? Colors.white.withOpacity(0.05) : Colors.transparent,
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
