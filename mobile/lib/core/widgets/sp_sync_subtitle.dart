import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_typography.dart';

class SpSyncSubtitle extends StatelessWidget {
  const SpSyncSubtitle({
    super.key,
    required this.branchName,
    required this.statusText,
    this.statusHighlight,
    this.highlightColor,
    this.iconColor,
    this.icon = Icons.cloud_done_outlined,
  });

  final String branchName;
  final String statusText;
  final String? statusHighlight;
  final Color? highlightColor;
  final Color? iconColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final effectiveIconColor =
        iconColor ?? highlightColor ?? SpColors.textSecondary;
    final baseStyle = SpTypography.tabular(SpTypography.labelSm);

    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(text: '$branchName  '),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Icon(
              icon,
              size: 14,
              color: effectiveIconColor,
            ),
          ),
          if (statusHighlight != null && statusHighlight!.isNotEmpty) ...[
            TextSpan(
              text: ' $statusHighlight',
              style: baseStyle.copyWith(
                color: highlightColor ?? SpColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (statusText.isNotEmpty) TextSpan(text: ' · $statusText'),
          ] else
            TextSpan(text: ' $statusText'),
        ],
      ),
      maxLines: 2,
      softWrap: true,
      overflow: TextOverflow.ellipsis,
    );
  }
}
// Authored by: Moazzam Samoo
