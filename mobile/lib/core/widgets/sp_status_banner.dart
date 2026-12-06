import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

enum SpBannerTone { info, warning, error }

class SpStatusBanner extends StatelessWidget {
  const SpStatusBanner({
    super.key,
    required this.message,
    required this.icon,
    this.tone = SpBannerTone.info,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final IconData icon;
  final SpBannerTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final bg = switch (tone) {
      SpBannerTone.info => SpColors.surfaceCard,
      SpBannerTone.warning => SpColors.surfaceKpiCyan,
      SpBannerTone.error => SpColors.errorSurface,
    };
    final border = tone == SpBannerTone.error
        ? SpColors.errorText.withValues(alpha: 0.3)
        : SpColors.borderSubtle;
    final fg =
        tone == SpBannerTone.error ? SpColors.errorText : SpColors.textPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SpTokens.space12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fg),
          const SizedBox(width: SpTokens.space12),
          Expanded(
            child: Text(
              message,
              style: SpTypography.bodyMd.copyWith(color: fg),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: SpTokens.space8),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: fg,
                minimumSize: const Size(
                  SpTokens.minTouchTarget,
                  SpTokens.minTouchTarget,
                ),
              ),
              child: Text(
                actionLabel!,
                style: SpTypography.bodyStrong.copyWith(color: fg),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
