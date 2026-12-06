import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_bottom_sheet.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../state/app_state_scope.dart';

class DemoModeSheet {
  static Future<void> show(BuildContext context) {
    return SpBottomSheet.show<void>(
      context,
      builder: (_) => const _DemoModeSheetBody(),
    );
  }
}

class _DemoModeSheetBody extends StatelessWidget {
  const _DemoModeSheetBody();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        SpTokens.space16,
        SpTokens.space16,
        SpTokens.space16,
        SpTokens.space16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.science_outlined,
                size: 24,
                color: SpColors.navy,
              ),
              const SizedBox(width: SpTokens.space12),
              const Expanded(
                child: Text(
                  'Demo · Nothing is saved',
                  style: SpTypography.headlineMd,
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 24,
                  color: SpColors.navy,
                ),
              ),
            ],
          ),
          const SizedBox(height: SpTokens.space12),
          SpKpiCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Showroom Pulse Demo · Saddar',
                  style: SpTypography.bodyStrong,
                ),
                const SizedBox(height: SpTokens.space8),
                Text(
                  'Explore the R1 owner workspace with synthetic local data for Stock, Installments, Customers, Reports, and Investment in read-only mode.',
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space16),
          const _BulletRow(
            icon: Icons.check_circle_outline_rounded,
            text: 'Includes sample Honda CG125 & CD70 records',
          ),
          const SizedBox(height: SpTokens.space12),
          const _BulletRow(
            icon: Icons.lock_outline_rounded,
            text: 'Read-only preview · Exit Demo clears session',
          ),
          const SizedBox(height: SpTokens.space24),
          SpPrimaryButton(
            label: 'Start Demo',
            onPressed: () {
              final rootNav = Navigator.of(context, rootNavigator: true);
              final controller = AppStateScope.read(context);
              controller.startDemo();
              Navigator.of(context).pop();
              rootNav.pushNamedAndRemoveUntil(SpRoutes.shell, (_) => false);
            },
          ),
          const SizedBox(height: SpTokens.space8),
          Center(
            child: SpTextAction(
              label: 'Back to Welcome',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletRow extends StatelessWidget {
  const _BulletRow({
    required this.icon,
    required this.text,
  });

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: SpColors.navy),
        const SizedBox(width: SpTokens.space12),
        Expanded(
          child: Text(
            text,
            style: SpTypography.bodyMd,
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
