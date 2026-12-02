import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/di/service_locator.dart';
import '../../../../core/widgets/phone_input_field.dart';
import '../../../../core/widgets/vo_scaffold.dart';
import '../../../../core/widgets/vo_text_field.dart';
import '../../../authentication/presentation/providers/auth_provider.dart';
import '../../../identity/data/users_repository.dart';

class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final _usersRepo = sl<UsersRepository>();

  void _showChangeDisplayNameDialog() {
    final authProvider = context.read<AuthProvider>();
    final controller = TextEditingController(text: authProvider.currentUser?.displayName ?? '');
    bool isSaving = false;
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Change Display Name'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VoTextField(
                label: 'Display Name',
                hint: 'e.g. Onkar',
                controller: controller,
                prefixIcon: const Icon(Icons.person_outline),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 8),
                Text(errorText!, style: const TextStyle(color: AppColors.alertRed, fontSize: 13)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final newName = controller.text.trim();
                      if (newName.isEmpty) return;

                      setDialogState(() {
                        isSaving = true;
                        errorText = null;
                      });

                      try {
                        await _usersRepo.updateProfile(displayName: newName);
                        // Refresh user state
                        await authProvider.checkAuthStatus();
                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx);
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Display name updated.')),
                        );
                        setState(() {});
                      } catch (e) {
                        if (dialogCtx.mounted) {
                          setDialogState(() {
                            isSaving = false;
                            errorText = 'Failed to update name: $e';
                          });
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    bool isSaving = false;
    String? errorText;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: const Text('Change Password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                VoTextField(
                  label: 'Current Password',
                  hint: '••••••••',
                  isPassword: true,
                  controller: currentPasswordController,
                  prefixIcon: const Icon(Icons.lock_outline),
                ),
                const SizedBox(height: 12),
                VoTextField(
                  label: 'New Password (min 8 chars)',
                  hint: '••••••••',
                  isPassword: true,
                  controller: newPasswordController,
                  prefixIcon: const Icon(Icons.lock_reset),
                ),
                const SizedBox(height: 12),
                VoTextField(
                  label: 'Confirm New Password',
                  hint: '••••••••',
                  isPassword: true,
                  controller: confirmPasswordController,
                  prefixIcon: const Icon(Icons.lock_reset),
                ),
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(errorText!, style: const TextStyle(color: AppColors.alertRed, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final current = currentPasswordController.text;
                      final newPwd = newPasswordController.text;
                      final confirmPwd = confirmPasswordController.text;

                      if (current.isEmpty) {
                        setDialogState(() => errorText = 'Please enter current password');
                        return;
                      }
                      if (newPwd.length < 8) {
                        setDialogState(() => errorText = 'New password must be at least 8 characters');
                        return;
                      }
                      if (newPwd != confirmPwd) {
                        setDialogState(() => errorText = 'Passwords do not match');
                        return;
                      }

                      setDialogState(() {
                        isSaving = true;
                        errorText = null;
                      });

                      try {
                        await _usersRepo.changePassword(
                          currentPassword: current,
                          newPassword: newPwd,
                        );
                        if (dialogCtx.mounted) {
                          Navigator.pop(dialogCtx);
                        }
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Password changed successfully.')),
                        );
                      } catch (e) {
                        if (dialogCtx.mounted) {
                          setDialogState(() {
                            isSaving = false;
                            errorText = 'Failed to change password: $e';
                          });
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePhoneDialog() {
    final phoneController = TextEditingController();
    final otpController = TextEditingController();
    final phoneKey = GlobalKey<PhoneInputFieldState>();
    bool otpSent = false;
    bool isProcessing = false;
    String? errorText;
    String normalizedPhone = '';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          title: Text(otpSent ? 'Verify New Phone' : 'Change Phone Number'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!otpSent) ...[
                  const Text(
                    'Enter your new phone number. A verification code will be sent to confirm ownership.',
                    style: TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                  ),
                  const SizedBox(height: 16),
                  PhoneInputField(
                    key: phoneKey,
                    controller: phoneController,
                  ),
                ] else ...[
                  Text(
                    'Enter the 6-digit verification code sent to $normalizedPhone',
                    style: const TextStyle(fontSize: 13, color: AppColors.lightTextSecondary),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: otpController,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(
                      hintText: '••••••',
                      counterText: '',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(errorText!, style: const TextStyle(color: AppColors.alertRed, fontSize: 13)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isProcessing
                  ? null
                  : () async {
                      final authProvider = context.read<AuthProvider>();

                      if (!otpSent) {
                        final fullPhone = phoneKey.currentState?.getFullE164Phone() ?? phoneController.text.trim();
                        if (fullPhone.isEmpty) return;

                        setDialogState(() {
                          isProcessing = true;
                          errorText = null;
                        });

                        try {
                          await authProvider.sendOtp(fullPhone);
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isProcessing = false;
                              otpSent = true;
                              normalizedPhone = fullPhone;
                            });
                          }
                        } catch (e) {
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isProcessing = false;
                              errorText = 'Failed to send OTP: $e';
                            });
                          }
                        }
                      } else {
                        // Verify OTP and complete phone change
                        final code = otpController.text.trim();
                        if (code.length != 6) {
                          setDialogState(() => errorText = 'Enter 6-digit OTP');
                          return;
                        }

                        setDialogState(() {
                          isProcessing = true;
                          errorText = null;
                        });

                        try {
                          final token = await authProvider.verifyOtp(normalizedPhone, code);
                          await _usersRepo.changePhone(
                            newPhoneNumber: normalizedPhone,
                            supabaseToken: token,
                          );
                          await authProvider.checkAuthStatus();

                          if (dialogCtx.mounted) {
                            Navigator.pop(dialogCtx);
                          }
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Phone number updated successfully.')),
                          );
                          setState(() {});
                        } catch (e) {
                          if (dialogCtx.mounted) {
                            setDialogState(() {
                              isProcessing = false;
                              errorText = 'Phone update failed: $e';
                            });
                          }
                        }
                      }
                    },
              child: isProcessing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(otpSent ? 'Confirm & Update' : 'Send Code'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    return VoScaffold(
      appBar: AppBar(
        title: const Text('Account & Profile'),
      ),
      body: ListView(
        children: [
          const SizedBox(height: 20),
          // User Avatar & Name Header
          Center(
            child: CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.primary,
              child: Text(
                (user?.displayName ?? user?.phoneNumber ?? 'U')[0].toUpperCase(),
                style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              user?.displayName ?? 'VO Chat User',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Center(
            child: Text(
              user?.phoneNumber ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(color: AppColors.lightTextSecondary),
            ),
          ),
          const SizedBox(height: 24),
          const Divider(thickness: 8, color: Color(0x10000000)),

          // Profile Settings
          ListTile(
            leading: const Icon(Icons.badge_outlined, color: AppColors.primary),
            title: const Text('Display Name'),
            subtitle: Text(user?.displayName ?? 'Not set'),
            trailing: const Icon(Icons.edit_outlined, size: 20),
            onTap: _showChangeDisplayNameDialog,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.phone_outlined, color: AppColors.primary),
            title: const Text('Phone Number'),
            subtitle: Text(user?.phoneNumber ?? ''),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showChangePhoneDialog,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.lock_outline, color: AppColors.primary),
            title: const Text('Change Password'),
            subtitle: const Text('Requires current password verification'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _showChangePasswordDialog,
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.devices_outlined, color: AppColors.primary),
            title: const Text('Active Devices & Sessions'),
            subtitle: const Text('Manage linked devices and revoke sessions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(RouteNames.devices),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
