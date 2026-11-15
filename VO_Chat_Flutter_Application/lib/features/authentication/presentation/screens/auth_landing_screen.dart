import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/route_names.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/vo_button.dart';
import '../../../../core/widgets/vo_scaffold.dart';

class AuthLandingScreen extends StatelessWidget {
  const AuthLandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return VoScaffold(
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shield_outlined,
                size: 72,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 24),
            Text('VO Chat', style: theme.textTheme.displayLarge),
            const SizedBox(height: 8),
            Text(
              'Privacy-first, end-to-end encrypted messaging with Secure Chat Visibility',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.lightTextSecondary,
              ),
            ),
            const Spacer(),
            VoButton(
              label: 'Sign In',
              onPressed: () {
                context.push(RouteNames.login);
              },
            ),
            const SizedBox(height: 12),
            VoButton(
              label: 'Create Account',
              variant: VoButtonVariant.secondary,
              onPressed: () {
                context.push(RouteNames.register);
              },
            ),
            const SizedBox(height: 12),
            VoButton(
              label: 'Settings & Privacy Info',
              variant: VoButtonVariant.outline,
              onPressed: () {
                context.push(RouteNames.settings);
              },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
