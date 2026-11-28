import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';

class ScvConcealedView extends StatelessWidget {
  final VoidCallback onUnlockRequested;
  final bool isAuthenticating;
  final String? errorMessage;

  const ScvConcealedView({
    super.key,
    required this.onUnlockRequested,
    this.isAuthenticating = false,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32.0, vertical: 24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.secureGreen.withValues(alpha: 0.12),
              ),
              child: const Icon(
                Icons.shield_rounded,
                size: 72,
                color: AppColors.secureGreen,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Secure Chat Visibility Active',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'This conversation is protected by Secure Chat Visibility. Messages remain concealed and cryptographically locked until you authenticate.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.lightTextSecondary,
                height: 1.4,
              ),
            ),
            if (errorMessage != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.alertRed.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.alertRed, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                onPressed: isAuthenticating ? null : onUnlockRequested,
                icon: isAuthenticating
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.fingerprint),
                label: Text(
                  isAuthenticating ? 'Authenticating...' : 'Unlock Conversation',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.lock_clock_outlined, size: 14, color: AppColors.lightTextSecondary),
                SizedBox(width: 4),
                Text(
                  'Conceals automatically on exit or app switch',
                  style: TextStyle(fontSize: 12, color: AppColors.lightTextSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
