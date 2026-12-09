import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpPrimaryButton extends StatelessWidget {
  const SpPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.loadingLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final String? loadingLabel;

  @override
  Widget build(BuildContext context) {
    final effectiveLabel = isLoading ? (loadingLabel ?? label) : label;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: SpTokens.minTouchTarget),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: SpColors.primary,
          foregroundColor: SpColors.onPrimary,
          disabledBackgroundColor: SpColors.primary.withValues(alpha: 0.45),
          disabledForegroundColor: SpColors.white,
          elevation: 0,
          shadowColor: Colors.transparent,
          minimumSize: const Size.fromHeight(SpTokens.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: SpTokens.space16,
            vertical: SpTokens.space12,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          ),
          textStyle: SpTypography.labelLg,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SpColors.white,
                ),
              ),
              const SizedBox(width: SpTokens.space8),
            ] else if (icon != null) ...[
              Icon(icon, size: 20, color: SpColors.white),
              const SizedBox(width: SpTokens.space8),
            ],
            Flexible(
              child: Text(
                effectiveLabel,
                textAlign: TextAlign.center,
                style: SpTypography.labelLg.copyWith(color: SpColors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpSecondaryButton extends StatelessWidget {
  const SpSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.borderColor = SpColors.borderControl,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color borderColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: SpTokens.minTouchTarget),
      child: OutlinedButton(
        onPressed: isLoading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          backgroundColor: SpColors.actionFill,
          foregroundColor: SpColors.actionInk,
          disabledForegroundColor: SpColors.textSecondary,
          elevation: 0,
          minimumSize: const Size.fromHeight(SpTokens.minTouchTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: SpTokens.space16,
            vertical: SpTokens.space12,
          ),
          side: BorderSide(
            color: onPressed == null ? SpColors.borderSubtle : borderColor,
            width: 1.25,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          ),
          textStyle: SpTypography.labelLg,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: SpColors.navy,
                ),
              ),
              const SizedBox(width: SpTokens.space8),
            ] else if (icon != null) ...[
              Icon(icon, size: 20, color: SpColors.navy),
              const SizedBox(width: SpTokens.space8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: SpTypography.labelLg.copyWith(
                  color: onPressed == null
                      ? SpColors.textSecondary
                      : SpColors.actionInk,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class SpTextAction extends StatelessWidget {
  const SpTextAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.underlined = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool underlined;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: SpColors.navy,
        minimumSize: const Size(SpTokens.minTouchTarget, SpTokens.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: SpTokens.space12,
          vertical: SpTokens.space12,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
        ),
      ),
      child: Text(
        label,
        style: SpTypography.bodyStrong.copyWith(
          decoration: underlined ? TextDecoration.underline : null,
          decorationColor: SpColors.navy,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
