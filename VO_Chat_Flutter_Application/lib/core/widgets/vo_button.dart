import 'package:flutter/material.dart';
import '../../app/theme/app_colors.dart';

enum VoButtonVariant {
  primary,
  secondary,
  outline,
}

class VoButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final VoButtonVariant variant;
  final IconData? icon;
  final double? width;

  const VoButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.variant = VoButtonVariant.primary,
    this.icon,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final backgroundColor = switch (variant) {
      VoButtonVariant.primary => AppColors.primary,
      VoButtonVariant.secondary => isDark ? AppColors.darkSurface : AppColors.lightBorder,
      VoButtonVariant.outline => Colors.transparent,
    };

    final foregroundColor = switch (variant) {
      VoButtonVariant.primary => Colors.white,
      VoButtonVariant.secondary => isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
      VoButtonVariant.outline => AppColors.primary,
    };

    final border = variant == VoButtonVariant.outline
        ? const BorderSide(color: AppColors.primary, width: 1.5)
        : BorderSide.none;

    Widget childWidget;
    if (isLoading) {
      childWidget = SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(foregroundColor),
        ),
      );
    } else if (icon != null) {
      childWidget = Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: foregroundColor),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ],
      );
    } else {
      childWidget = Text(
        label,
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      );
    }

    return SizedBox(
      width: width ?? double.infinity,
      height: 48,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: foregroundColor,
          elevation: 0,
          side: border,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        onPressed: isLoading ? null : onPressed,
        child: childWidget,
      ),
    );
  }
}
