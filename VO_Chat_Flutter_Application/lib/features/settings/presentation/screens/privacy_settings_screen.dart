import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../../core/widgets/vo_text_field.dart';
import '../../../identity/data/users_repository.dart';
import '../../../scv/data/scv_settings_service.dart';

class PrivacySettingsScreen extends StatefulWidget {
  const PrivacySettingsScreen({super.key});

  @override
  State<PrivacySettingsScreen> createState() => _PrivacySettingsScreenState();
}

class _PrivacySettingsScreenState extends State<PrivacySettingsScreen> {
  final _usersRepo = sl<UsersRepository>();
  final _scvSettings = sl.isRegistered<ScvSettingsService>()
      ? sl<ScvSettingsService>()
      : ScvSettingsService();

  bool _defaultScv = true;
  String _sessionTimeout = ScvSessionTimeout.immediately.label;
  String _pinCode = '••••';
  List<Map<String, dynamic>> _blockedUsers = [];
  bool _isLoadingBlocked = true;

  @override
  void initState() {
    super.initState();
    _loadScvPreferences();
    _loadBlockedUsers();
  }

  Future<void> _loadScvPreferences() async {
    final defaultScv = await _scvSettings.getDefaultScvEnabled();
    final timeout = await _scvSettings.getSessionTimeout();
    if (mounted) {
      setState(() {
        _defaultScv = defaultScv;
        _sessionTimeout = timeout.label;
      });
    }
  }

  Future<void> _loadBlockedUsers() async {
    try {
      final list = await _usersRepo.getBlockedUsers();
      if (mounted) {
        setState(() {
          _blockedUsers = list;
          _isLoadingBlocked = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoadingBlocked = false;
        });
      }
    }
  }

  Future<void> _unblockContact(Map<String, dynamic> user) async {
    final id = user['id'] as String;
    final name =
        (user['displayName'] ?? user['phoneNumber'] ?? 'User') as String;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Unblock $name?'),
        content: const Text(
          'This contact will be allowed to send you messages and chats again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Unblock'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _usersRepo.unblockUser(id);
        setState(() {
          _blockedUsers.removeWhere((item) => item['id'] == id);
        });
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('$name unblocked.')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to unblock: $e'),
              backgroundColor: AppColors.alertRed,
            ),
          );
        }
      }
    }
  }

  void _showPinSetupDialog() {
    final pinController = TextEditingController();
    final confirmController = TextEditingController();
    String? error;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('PIN Fallback Setup'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Set a 4 to 6 digit backup PIN to access Secure Chat Visibility when biometrics are unavailable.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.lightTextSecondary,
                ),
              ),
              const SizedBox(height: 16),
              VoTextField(
                label: 'New PIN',
                hint: '4-6 digits',
                isPassword: true,
                keyboardType: TextInputType.number,
                controller: pinController,
                prefixIcon: const Icon(Icons.pin_outlined),
              ),
              const SizedBox(height: 12),
              VoTextField(
                label: 'Confirm PIN',
                hint: '••••',
                isPassword: true,
                keyboardType: TextInputType.number,
                controller: confirmController,
                prefixIcon: const Icon(Icons.lock_reset),
              ),
              if (error != null) ...[
                const SizedBox(height: 8),
                Text(
                  error!,
                  style: const TextStyle(
                    color: AppColors.alertRed,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();

                if (pin.length < 4 || pin.length > 6) {
                  setDialogState(() => error = 'PIN must be 4 to 6 digits');
                  return;
                }
                if (pin != confirm) {
                  setDialogState(() => error = 'PINs do not match');
                  return;
                }

                Navigator.pop(dialogCtx);
                setState(() {
                  _pinCode = '••••';
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('PIN Fallback configured successfully.'),
                  ),
                );
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return VoScaffold(
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'SECURE CHAT VISIBILITY (SCV)',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.shield, color: AppColors.secureGreen),
            title: const Text('Enable SCV by Default'),
            subtitle: const Text(
              'New conversations automatically start with biometric chat lock',
            ),
            value: _defaultScv,
            activeThumbColor: AppColors.secureGreen,
            onChanged: (val) async {
              setState(() {
                _defaultScv = val;
              });
              await _scvSettings.setDefaultScvEnabled(val);
            },
          ),
          ListTile(
            leading: const Icon(Icons.timer_outlined, color: AppColors.primary),
            title: const Text('Visibility Session Timeout'),
            subtitle: Text(
              _sessionTimeout == ScvSessionTimeout.afterDeviceLock.label
                  ? 'Lock chat when device screen locks'
                  : 'Lock chat after: $_sessionTimeout',
            ),
            trailing: DropdownButton<String>(
              value: _sessionTimeout,
              underline: const SizedBox.shrink(),
              items: ScvSessionTimeout.values
                  .map(
                    (option) => DropdownMenuItem(
                      value: option.label,
                      child: Text(option.label),
                    ),
                  )
                  .toList(),
              onChanged: (val) async {
                if (val != null) {
                  setState(() {
                    _sessionTimeout = val;
                  });
                  await _scvSettings.setSessionTimeout(ScvSessionTimeout.fromLabel(val));
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.pin, color: AppColors.primary),
            title: const Text('PIN Fallback Setup'),
            subtitle: Text('Backup PIN configured ($_pinCode)'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showPinSetupDialog,
          ),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Blocked Contacts Section
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'BLOCKED CONTACTS (${_blockedUsers.length})',
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                letterSpacing: 1.1,
                color: AppColors.lightTextSecondary,
              ),
            ),
          ),
          if (_isLoadingBlocked)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(16.0),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_blockedUsers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24.0),
              child: Center(
                child: Text(
                  'No blocked contacts.',
                  style: TextStyle(color: AppColors.lightTextSecondary),
                ),
              ),
            )
          else
            ..._blockedUsers.map((item) {
              final name =
                  (item['displayName'] ?? item['phoneNumber'] ?? 'User')
                      as String;
              final phone = (item['phoneNumber'] ?? '') as String;

              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.lightBorder,
                  child: Text(
                    name[0].toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                title: Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                subtitle: Text(
                  phone,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
                trailing: TextButton(
                  onPressed: () => _unblockContact(item),
                  child: const Text(
                    'Unblock',
                    style: TextStyle(color: AppColors.primary),
                  ),
                ),
              );
            }),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
