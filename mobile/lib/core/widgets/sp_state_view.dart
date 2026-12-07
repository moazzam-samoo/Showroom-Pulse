import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';
import 'sp_buttons.dart';

class SpStateView extends StatelessWidget {
  const SpStateView._({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isLoading = false,
  });

  factory SpStateView.loading({String message = 'Loading showroom data...'}) {
    return SpStateView._(
      icon: Icons.hourglass_empty_rounded,
      title: 'Loading',
      message: message,
      isLoading: true,
    );
  }

  factory SpStateView.empty({
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
    IconData icon = Icons.inbox_outlined,
  }) {
    return SpStateView._(
      icon: icon,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  factory SpStateView.error({
    String title = 'Could not load information',
    required String message,
    required VoidCallback onRetry,
    String actionLabel = 'Retry',
  }) {
    return SpStateView._(
      icon: Icons.cloud_off_outlined,
      title: title,
      message: message,
      actionLabel: actionLabel,
      onAction: onRetry,
    );
  }

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(SpTokens.space24),
      decoration: BoxDecoration(
        color: SpColors.surfaceCard,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isLoading) ...[
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: SpColors.navy,
              ),
            ),
          ] else ...[
            Icon(icon, size: 32, color: SpColors.navy),
          ],
          const SizedBox(height: SpTokens.space12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: SpTypography.headlineMd,
          ),
          const SizedBox(height: SpTokens.space8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: SpTokens.space16),
            SpSecondaryButton(
              label: actionLabel!,
              onPressed: onAction,
            ),
          ],
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
