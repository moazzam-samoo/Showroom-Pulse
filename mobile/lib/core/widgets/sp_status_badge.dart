import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpStatusBadge extends StatelessWidget {
  const SpStatusBadge({
    super.key,
    required this.label,
    this.icon,
    this.emphasized = false,
    this.error = false,
    this.filledColor,
  });

  final String label;
  final IconData? icon;
  final bool emphasized;
  final bool error;
  final Color? filledColor;

  @override
  Widget build(BuildContext context) {
    final bg = filledColor ??
        (error
            ? SpColors.errorSurface
            : emphasized
                ? SpColors.surfaceKpiCyan
                : SpColors.surfaceCard);
    final border = filledColor ??
        (error
            ? SpColors.errorText.withValues(alpha: 0.35)
            : SpColors.borderSubtle);
    final fg = filledColor != null
        ? SpColors.white
        : (error ? SpColors.errorText : SpColors.navy);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SpTokens.space8 + 2,
        vertical: SpTokens.space4,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SpTokens.radiusFull),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: SpTokens.space4),
          ],
          Flexible(
            child: Text(
              label,
              style: SpTypography.labelSm.copyWith(
                color: fg,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
