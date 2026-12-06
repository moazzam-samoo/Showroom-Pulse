import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';

class SpKpiCard extends StatelessWidget {
  const SpKpiCard({
    super.key,
    required this.child,
    this.cyanTint = false,
    this.selected = false,
    this.onTap,
    this.padding = const EdgeInsets.all(SpTokens.space16),
  });

  final Widget child;
  final bool cyanTint;
  final bool selected;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bg = cyanTint ? SpColors.surfaceKpiCyan : SpColors.surfaceCard;
    final border = selected
        ? Border.all(color: SpColors.navy, width: 1.5)
        : null;

    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        border: border,
      ),
      child: child,
    );

    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(SpTokens.radiusCard),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        splashColor: SpColors.surfaceSelected,
        highlightColor: SpColors.surfaceSelected,
        child: box,
      ),
    );
  }
}
// Authored by: Moazzam Samoo
