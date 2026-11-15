import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/platform/platform_info.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final config = sl<AppConfig>();
    final platformInfo = sl<PlatformInfo>();
    final authProvider = context.watch<AuthProvider>();
    final theme = Theme.of(context);

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Settings & Privacy'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          _buildSectionHeader('Account & Devices', theme),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.devices, color: AppColors.primary),
                  title: const Text('Linked Devices'),
                  subtitle: const Text('Manage active devices and revoke access'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(RouteNames.devices),
                ),
                if (authProvider.currentUser != null) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.phone_outlined, color: AppColors.primary),
                    title: const Text('Phone Number'),
                    trailing: Text(authProvider.currentUser!.phoneNumber),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.logout, color: AppColors.alertRed),
                    title: const Text('Sign Out', style: TextStyle(color: AppColors.alertRed)),
                    onTap: () async {
                      await authProvider.logout();
                      if (context.mounted) {
                        context.go(RouteNames.authLanding);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Security & Privacy', theme),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.security, color: AppColors.secureGreen),
                  title: const Text('Secure Chat Visibility (SCV)'),
                  subtitle: const Text('Gating protected message content behind device authentication'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Phase 5',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: AppColors.primary),
                  title: const Text('End-to-End Encryption'),
                  subtitle: const Text('Sender device encryption with recipient device decryption'),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'Phase 4',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionHeader('Environment & System', theme),
          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Application Name'),
                  trailing: Text(config.appName, style: theme.textTheme.bodyMedium),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Environment'),
                  trailing: Text(config.environment.name.toUpperCase(), style: theme.textTheme.bodyMedium),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Platform'),
                  trailing: Text(platformInfo.platformName, style: theme.textTheme.bodyMedium),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('API Base URL'),
                  subtitle: Text(
                    config.apiBaseUrl,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Supabase Project'),
                  subtitle: Text(
                    config.supabaseUrl.isNotEmpty ? config.supabaseUrl : 'Not configured (add in .env)',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (config.hasSupabaseConfig ? AppColors.secureGreen : AppColors.lockAmber)
                          .withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      config.hasSupabaseConfig ? 'CONFIGURED' : 'PENDING .ENV',
                      style: TextStyle(
                        fontSize: 10,
                        color: config.hasSupabaseConfig ? AppColors.secureGreen : AppColors.lockAmber,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.titleMedium?.copyWith(
          color: AppColors.primary,
        ),
      ),
    );
  }
}
