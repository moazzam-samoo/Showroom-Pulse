import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpDemoBanner extends StatelessWidget {
  const SpDemoBanner({
    super.key,
    required this.onExitDemo,
  });

  final VoidCallback onExitDemo;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: 'Demo mode active. Nothing is saved.',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: SpTokens.space16,
          vertical: SpTokens.space8,
        ),
        decoration: const BoxDecoration(
          color: SpColors.surfaceKpiCyan,
          border: Border(
            bottom: BorderSide(color: SpColors.borderSubtle),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.science_outlined,
              size: 18,
              color: SpColors.navy,
            ),
            const SizedBox(width: SpTokens.space8),
            const Expanded(
              child: Text(
                'Demo · Nothing is saved',
                style: SpTypography.bodyStrong,
              ),
            ),
            TextButton(
              onPressed: onExitDemo,
              style: TextButton.styleFrom(
                foregroundColor: SpColors.navy,
                minimumSize: const Size(
                  SpTokens.minTouchTarget,
                  SpTokens.minTouchTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: SpTokens.space12,
                ),
              ),
              child: const Text(
                'Exit Demo',
                style: SpTypography.bodyStrong,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
