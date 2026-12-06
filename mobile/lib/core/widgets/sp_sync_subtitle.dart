import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpSyncSubtitle extends StatelessWidget {
  const SpSyncSubtitle({
    super.key,
    required this.branchName,
    required this.statusText,
    this.icon = Icons.cloud_done_outlined,
  });

  final String branchName;
  final String statusText;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            branchName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SpTypography.labelSm,
          ),
        ),
        const SizedBox(width: SpTokens.space4),
        Icon(icon, size: 14, color: SpColors.textSecondary),
        const SizedBox(width: SpTokens.space4),
        Flexible(
          child: Text(
            statusText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SpTypography.tabular(SpTypography.labelSm),
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
