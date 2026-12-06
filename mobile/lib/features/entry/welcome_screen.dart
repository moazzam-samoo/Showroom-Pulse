import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_logo.dart';
import 'demo_mode_sheet.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SpColors.surfaceCanvas,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpTokens.space8,
                vertical: SpTokens.space4,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (kDebugMode)
                    IconButton(
                      tooltip: 'Preview Scenarios',
                      onPressed: () => SpDebugSheet.show(context),
                      icon: const Icon(
                        Icons.tune_rounded,
                        color: SpColors.textSecondary,
                      ),
                    )
                  else
                    const SizedBox(width: SpTokens.minTouchTarget),
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamed(SpRoutes.privacyPublic),
                    style: TextButton.styleFrom(
                      foregroundColor: SpColors.textSecondary,
                      minimumSize: const Size(
                        SpTokens.minTouchTarget,
                        SpTokens.minTouchTarget,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: SpTokens.space12,
                      ),
                    ),
                    child: Text(
                      'Privacy',
                      style: SpTypography.bodyStrong.copyWith(
                        color: SpColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: SpTokens.space24,
                      vertical: SpTokens.space16,
                    ),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: (constraints.maxHeight - 32).clamp(0, 2000),
                      ),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const SpLogo(
                              size: 88,
                              clearSpace: SpTokens.space8,
                            ),
                            const SizedBox(height: SpTokens.space16),
                            const Text(
                              'Showroom Pulse',
                              textAlign: TextAlign.center,
                              style: SpTypography.displayLg,
                            ),
                            const SizedBox(height: SpTokens.space12),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 300),
                              child: Text(
                                'Check showroom sales, stock, and installment collections on Android with Cloud sync from your branch PC.',
                                textAlign: TextAlign.center,
                                style: SpTypography.bodyMd.copyWith(
                                  color: SpColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                SpTokens.space16,
                SpTokens.space8,
                SpTokens.space16,
                SpTokens.space16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SpPrimaryButton(
                    label: 'Sign In',
                    onPressed: () =>
                        Navigator.of(context).pushNamed(SpRoutes.signIn),
                  ),
                  const SizedBox(height: SpTokens.space12),
                  SpSecondaryButton(
                    label: 'Enter Pairing Code',
                    icon: Icons.qr_code_scanner_rounded,
                    onPressed: () =>
                        Navigator.of(context).pushNamed(SpRoutes.pairing),
                  ),
                  const SizedBox(height: SpTokens.space8),
                  Center(
                    child: SpTextAction(
                      label: 'View Demo',
                      onPressed: () => DemoModeSheet.show(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
