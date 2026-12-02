import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final theme = Theme.of(context);
    final user = authProvider.currentUser;

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        children: [
          const SizedBox(height: 12),
          // Self Profile Header Tile
          InkWell(
            onTap: () => context.push(RouteNames.settingsAccount),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      (user?.displayName ?? user?.phoneNumber ?? 'U')[0].toUpperCase(),
                      style: const TextStyle(fontSize: 24, color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.displayName ?? 'VO Chat User',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.phoneNumber ?? '',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.lightTextSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: AppColors.lightTextSecondary),
                ],
              ),
            ),
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // 4 Category-First Tiles (CR-007)
          _buildCategoryTile(
            context: context,
            icon: Icons.person_outline,
            iconColor: AppColors.primary,
            title: 'Account & Profile',
            subtitle: 'Display name, password, phone number, active sessions',
            route: RouteNames.settingsAccount,
          ),
          const Divider(height: 1, indent: 64),
          _buildCategoryTile(
            context: context,
            icon: Icons.security_outlined,
            iconColor: AppColors.secureGreen,
            title: 'Privacy & Security',
            subtitle: 'Secure Chat Visibility (SCV), PIN fallback, blocked contacts',
            route: RouteNames.settingsPrivacy,
          ),
          const Divider(height: 1, indent: 64),
          _buildCategoryTile(
            context: context,
            icon: Icons.notifications_none_outlined,
            iconColor: Colors.deepPurple,
            title: 'Notifications',
            subtitle: 'Message alerts, sound, generic privacy-safe previews',
            route: RouteNames.settingsNotifications,
          ),
          const Divider(height: 1, indent: 64),
          _buildCategoryTile(
            context: context,
            icon: Icons.storage_outlined,
            iconColor: Colors.teal,
            title: 'Storage & Media',
            subtitle: 'Encrypted database, cached data, auto-download',
            route: RouteNames.settingsStorage,
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // App Info & Sign Out
          ListTile(
            leading: const Icon(Icons.info_outline, color: AppColors.lightTextSecondary),
            title: const Text('About VO Chat'),
            subtitle: const Text('Version 1.0.0 (Zero-Knowledge E2EE)'),
          ),
          const Divider(height: 1, indent: 64),
          ListTile(
            leading: const Icon(Icons.logout, color: AppColors.alertRed),
            title: const Text('Sign Out', style: TextStyle(color: AppColors.alertRed, fontWeight: FontWeight.bold)),
            onTap: () async {
              final confirmed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign Out?'),
                  content: const Text('Are you sure you want to sign out of this device?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertRed, foregroundColor: Colors.white),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Sign Out'),
                    ),
                  ],
                ),
              );

              if (confirmed == true && context.mounted) {
                await authProvider.logout();
                if (context.mounted) {
                  context.go(RouteNames.authLanding);
                }
              }
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildCategoryTile({
    required BuildContext context,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String route,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CircleAvatar(
        radius: 20,
        backgroundColor: iconColor.withValues(alpha: 0.12),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
      ),
      trailing: const Icon(Icons.chevron_right, size: 20, color: AppColors.lightTextSecondary),
      onTap: () => context.push(route),
    );
  }
}
