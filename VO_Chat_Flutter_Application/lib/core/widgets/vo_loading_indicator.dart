import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

class VoLoadingIndicator extends StatelessWidget {
  final double size;
  final Color? color;
  final String? message;

  const VoLoadingIndicator({
    super.key,
    this.size = 32,
    this.color,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              valueColor: AlwaysStoppedAnimation<Color>(color ?? AppColors.primary),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 12),
            Text(
              message!,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.lightTextSecondary,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
