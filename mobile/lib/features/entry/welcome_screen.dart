import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_logo.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../state/app_state_scope.dart';
import 'demo_mode_sheet.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notice = AppStateScope.maybeOf(context)?.welcomeNotice;
    final linkStyle = TextButton.styleFrom(
      minimumSize: const Size(SpTokens.minTouchTarget, SpTokens.minTouchTarget),
    );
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
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton(
                      style: linkStyle,
                      onPressed: () =>
                          Navigator.of(context).pushNamed(SpRoutes.aboutUs),
                      child: const Text('About Us',
                          style: SpTypography.bodyStrong),
                    ),
                    TextButton(
                      style: linkStyle,
                      onPressed: () => Navigator.of(context)
                          .pushNamed(SpRoutes.privacyPublic),
                      child:
                          const Text('Privacy', style: SpTypography.bodyStrong),
                    ),
                  ],
                ),
              ),
            ),
            if (notice != null)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: SpTokens.space16),
                child: SpStatusBanner(
                  message: notice,
                  icon: Icons.cloud_off_rounded,
                  tone: SpBannerTone.warning,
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
                                'See your showroom sales, stock, and installments on your phone.',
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
