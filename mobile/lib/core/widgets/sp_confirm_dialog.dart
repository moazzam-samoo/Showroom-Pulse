import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';
import 'sp_buttons.dart';

class SpConfirmDialog {
  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    String cancelLabel = 'Cancel',
    IconData icon = Icons.info_outline_rounded,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: SpColors.overlayScrim,
      builder: (ctx) {
        return Dialog(
          backgroundColor: SpColors.white,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SpTokens.radiusSheet),
          ),
          child: Padding(
            padding: const EdgeInsets.all(SpTokens.space24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 24, color: SpColors.navy),
                    const SizedBox(width: SpTokens.space12),
                    Expanded(
                      child: Text(title, style: SpTypography.headlineMd),
                    ),
                  ],
                ),
                const SizedBox(height: SpTokens.space12),
                Text(
                  message,
                  style: SpTypography.bodyMd
                      .copyWith(color: SpColors.textSecondary),
                ),
                const SizedBox(height: SpTokens.space24),
                SpPrimaryButton(
                  label: confirmLabel,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
                const SizedBox(height: SpTokens.space8),
                SpSecondaryButton(
                  label: cancelLabel,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
              ],
            ),
          ),
        );
      },
    );
    return result ?? false;
  }
}
// Authored by: Moazzam Samoo
