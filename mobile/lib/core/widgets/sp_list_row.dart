import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpListRow extends StatelessWidget {
  const SpListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showDivider = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: SpColors.white,
          child: InkWell(
            onTap: onTap,
            splashColor: SpColors.surfaceSelected,
            highlightColor: SpColors.surfaceSelected,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: SpTokens.minTouchTarget + 8,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: SpTokens.space12,
                ),
                child: Row(
                  children: [
                    if (leading != null) ...[
                      leading!,
                      const SizedBox(width: SpTokens.space12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: SpTypography.bodyStrong,
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: SpTokens.space4),
                            Text(
                              subtitle!,
                              style: SpTypography.labelSm,
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (trailing != null) ...[
                      const SizedBox(width: SpTokens.space12),
                      trailing!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDivider) const Divider(height: 1),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
