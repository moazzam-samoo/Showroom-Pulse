import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_typography.dart';

class SpInitialsAvatar extends StatelessWidget {
  const SpInitialsAvatar({
    super.key,
    required this.initials,
    this.size = 44,
  });

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: SpColors.surfaceCard,
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: SpTypography.bodyStrong,
      ),
    );
  }
}
// Authored by: Moazzam Samoo
