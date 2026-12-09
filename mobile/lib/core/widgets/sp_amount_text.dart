import 'package:flutter/material.dart';

import '../theme/sp_typography.dart';

class SpAmountText extends StatelessWidget {
  const SpAmountText(
    this.formatted, {
    super.key,
    this.style = SpTypography.bodyStrong,
    this.textAlign = TextAlign.end,
    this.maxLines = 1,
  });

  final String formatted;
  final TextStyle style;
  final TextAlign textAlign;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return Text(
      formatted,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: SpTypography.tabular(style),
    );
  }
}
// Authored by: Moazzam Samoo
