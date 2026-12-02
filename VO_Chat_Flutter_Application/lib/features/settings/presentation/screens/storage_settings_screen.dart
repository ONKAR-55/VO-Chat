import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/vo_scaffold.dart';

class StorageSettingsScreen extends StatefulWidget {
  const StorageSettingsScreen({super.key});

  @override
  State<StorageSettingsScreen> createState() => _StorageSettingsScreenState();
}

class _StorageSettingsScreenState extends State<StorageSettingsScreen> {
  String _mediaAutoDownload = 'Wi-Fi & Cellular';
  String _cacheSize = '1.4 MB';

  Future<void> _clearCachedData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Temporary Cache?'),
        content: const Text(
          'This will clear temporary in-memory cached media and logs. Your encrypted local database records will remain secure.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.alertRed, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear Cache'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() {
        _cacheSize = '0 KB';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cache cleared successfully.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Storage & Media'),
      ),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'STORAGE USAGE',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storage, color: AppColors.primary),
            title: const Text('Local Encrypted Database'),
            subtitle: const Text('SQLite database protected by SQLCipher AES-256'),
            trailing: const Text(
              '3.8 MB',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextSecondary),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.cached, color: AppColors.primary),
            title: const Text('Cached Data'),
            subtitle: const Text('Temporary session files and cached avatars'),
            trailing: Text(
              _cacheSize,
              style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.lightTextSecondary),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: OutlinedButton.icon(
              icon: const Icon(Icons.delete_sweep_outlined, color: AppColors.alertRed),
              label: const Text('Clear Cached Data', style: TextStyle(color: AppColors.alertRed)),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.alertRed),
              ),
              onPressed: _clearCachedData,
            ),
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Media Auto-Download Section (Prepared for Post-MVP Attachments)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'MEDIA AUTO-DOWNLOAD',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.download_for_offline_outlined, color: AppColors.primary),
            title: const Text('When using mobile data & Wi-Fi'),
            subtitle: Text('Current: $_mediaAutoDownload'),
            trailing: DropdownButton<String>(
              value: _mediaAutoDownload,
              underline: const SizedBox.shrink(),
              items: const [
                DropdownMenuItem(value: 'Wi-Fi & Cellular', child: Text('Wi-Fi & Cellular')),
                DropdownMenuItem(value: 'Wi-Fi only', child: Text('Wi-Fi only')),
                DropdownMenuItem(value: 'Never', child: Text('Never')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _mediaAutoDownload = val;
                  });
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}
