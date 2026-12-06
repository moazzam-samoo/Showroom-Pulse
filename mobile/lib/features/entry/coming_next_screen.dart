import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_kpi_card.dart';

/// Temporary placeholder route for screens scheduled next in the build order.
class ComingNextScreen extends StatelessWidget {
  const ComingNextScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.description,
  });

  final String title;
  final String subtitle;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SpAppBar(
        title: title,
        subtitle: subtitle,
        showBack: true,
        onBack: () {
          final nav = Navigator.of(context);
          if (nav.canPop()) {
            nav.pop();
          } else {
            nav.pushReplacementNamed(SpRoutes.welcome);
          }
        },
      ),
      body: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SpKpiCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: SpTypography.headlineMd),
                  const SizedBox(height: SpTokens.space8),
                  Text(
                    description,
                    style: SpTypography.bodyMd.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            SpSecondaryButton(
              label: 'Back to Welcome',
              onPressed: () => Navigator.of(context).pushNamedAndRemoveUntil(
                SpRoutes.welcome,
                (_) => false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
