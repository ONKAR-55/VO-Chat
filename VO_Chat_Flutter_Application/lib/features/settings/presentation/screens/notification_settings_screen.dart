import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/vo_scaffold.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  bool _enableNotifications = true;
  bool _enableSound = true;
  bool _enableVibration = true;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return VoScaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'MESSAGE ALERTS',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(
              Icons.notifications_active_outlined,
              color: AppColors.primary,
            ),
            title: const Text('Show Notifications'),
            subtitle: const Text('Receive push alerts for incoming messages'),
            value: _enableNotifications,
            activeThumbColor: AppColors.primary,
            onChanged: (val) {
              setState(() {
                _enableNotifications = val;
              });
            },
          ),
          SwitchListTile(
            secondary: const Icon(
              Icons.volume_up_outlined,
              color: AppColors.primary,
            ),
            title: const Text('Sound Alerts'),
            subtitle: const Text('Play sound on new incoming messages'),
            value: _enableSound,
            activeThumbColor: AppColors.primary,
            onChanged: _enableNotifications
                ? (val) {
                    setState(() {
                      _enableSound = val;
                    });
                  }
                : null,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration, color: AppColors.primary),
            title: const Text('Vibrate'),
            subtitle: const Text('Vibrate phone when message arrives'),
            value: _enableVibration,
            activeThumbColor: AppColors.primary,
            onChanged: _enableNotifications
                ? (val) {
                    setState(() {
                      _enableVibration = val;
                    });
                  }
                : null,
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Privacy Preview Guarantee Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'PRIVACY GUARANTEE',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.secureGreen.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.secureGreen.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.security,
                  color: AppColors.secureGreen,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Zero Plaintext Notification Preview',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppColors.secureGreen,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'VO Chat enforces strict privacy for all notifications. Push notifications sent through Apple APNs and Google FCM contain only generic previews ("New message received") and never display plaintext messages, decrypted content, or caller identities on your lock screen.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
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
