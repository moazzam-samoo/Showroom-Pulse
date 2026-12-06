import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpBikePlaceholder extends StatelessWidget {
  const SpBikePlaceholder({
    super.key,
    this.isHero = false,
  });

  final bool isHero;

  @override
  Widget build(BuildContext context) {
    if (isHero) {
      return Semantics(
        label: 'Bike image placeholder. Photos are not synced in R1.',
        child: Container(
          height: 180,
          width: double.infinity,
          decoration: BoxDecoration(
            color: SpColors.white,
            borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            border: Border.all(color: SpColors.borderSubtle),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.two_wheeler_outlined,
                size: 56,
                color: SpColors.navy,
              ),
              const SizedBox(height: SpTokens.space8),
              Text(
                'Photos not synced in R1',
                style: SpTypography.labelSm,
              ),
            ],
          ),
        ),
      );
    }

    return Semantics(
      label: 'Bike placeholder icon',
      child: Container(
        width: 52,
        height: 44,
        decoration: BoxDecoration(
          color: SpColors.surfaceCard,
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          border: Border.all(color: SpColors.borderSubtle),
        ),
        child: const Icon(
          Icons.two_wheeler_outlined,
          size: 24,
          color: SpColors.navy,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
