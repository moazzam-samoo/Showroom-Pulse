import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_confirm_dialog.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class AccountPrivacyScreen extends StatelessWidget {
  const AccountPrivacyScreen({super.key, this.publicOnly = false});

  final bool publicOnly;

  Future<void> _confirmClearCache(
    BuildContext context,
    MockAppController controller,
  ) async {
    final confirmed = await SpConfirmDialog.show(
      context,
      title: 'Clear saved documents?',
      message:
          'Clear the sample documents shown on this phone?',
      confirmLabel: 'Clear Documents',
      icon: Icons.cleaning_services_outlined,
    );
    if (!confirmed || !context.mounted) return;
    controller.clearCachedDocuments();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sample documents cleared.')),
    );
  }

  Future<void> _confirmAccountDeletion(
    BuildContext context,
    MockAppController controller,
  ) async {
    final confirmed = await SpConfirmDialog.show(
      context,
      title: 'Request account deletion?',
      message:
          'Try the account deletion steps with a sample account.',
      confirmLabel: 'Confirm Request',
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !context.mounted) return;
    await controller.requestAccountDeletion();
  }

  @override
  Widget build(BuildContext context) {
    if (publicOnly) {
      return Scaffold(
        appBar: const SpAppBar(
          title: 'Account & Privacy',
          subtitle: 'Privacy Policy',
          showBack: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(SpTokens.space16),
          children: const [
            _PolicyCard(
              title: 'What you can see on your phone',
              body:
                  'The phone app shows sales, stock, installments, and capital. Use your showroom computer to make changes.',
            ),
            SizedBox(height: SpTokens.space12),
            _PolicyCard(
              title: 'Private documents',
              body:
                  'Open full customer ID records, signed agreements, and bike photos on your showroom computer.',
            ),
            SizedBox(height: SpTokens.space12),
            _PolicyCard(
              title: 'Saved documents and account deletion',
              body:
                  'In Settings → Account & Privacy, owners can clear documents from this phone or request account deletion.',
            ),
          ],
        ),
      );
    }

    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final cacheLabel = '${ws.cachedDocsMb.toStringAsFixed(1)} MB';

    return Scaffold(
      appBar: SpAppBar(
        title: 'Account & Privacy',
        showBack: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space48,
        ),
        children: [
          const Text('Documents on this phone', style: SpTypography.headlineMd),
          const SizedBox(height: SpTokens.space12),
          Container(
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: BoxDecoration(
              color: SpColors.surfaceCard,
              borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Saved documents',
                        style: SpTypography.bodyStrong,
                      ),
                    ),
                    Text(
                      cacheLabel,
                      style: SpTypography.tabular(SpTypography.bodyStrong),
                    ),
                  ],
                ),
                const SizedBox(height: SpTokens.space8),
                Text(
                  'Clear documents stored for offline viewing on this phone.',
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                SpSecondaryButton(
                  label: 'Clear saved documents',
                  onPressed: ws.cachedDocsMb > 0
                      ? () => _confirmClearCache(context, controller)
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space24),
          const Text('Account Deletion', style: SpTypography.headlineMd),
          const SizedBox(height: SpTokens.space12),
          Container(
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: BoxDecoration(
              color: SpColors.surfaceCard,
              borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'See how to request account deletion with a sample account.',
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                _buildDeletionControls(context, controller, ws.deletionState),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeletionControls(
    BuildContext context,
    MockAppController controller,
    DeletionRequestState state,
  ) {
    switch (state) {
      case DeletionRequestState.idle:
        return SpPrimaryButton(
          label: 'Request account deletion',
          icon: Icons.delete_outline_rounded,
          onPressed: () => _confirmAccountDeletion(context, controller),
        );
      case DeletionRequestState.submitting:
        return const SpPrimaryButton(
          label: 'Request account deletion',
          isLoading: true,
          loadingLabel: 'Submitting request...',
          onPressed: null,
        );
      case DeletionRequestState.submitted:
        return const SpStatusBanner(
          message:
              'Account deletion example complete. This was a practice request.',
          icon: Icons.check_circle_outline_rounded,
          tone: SpBannerTone.info,
        );
      case DeletionRequestState.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SpStatusBanner(
              message:
                  'The practice request failed. Please try again.',
              icon: Icons.error_outline_rounded,
              tone: SpBannerTone.error,
            ),
            const SizedBox(height: SpTokens.space12),
            SpPrimaryButton(
              label: 'Retry Request',
              onPressed: controller.requestAccountDeletion,
            ),
          ],
        );
    }
  }
}

class _PolicyCard extends StatelessWidget {
  const _PolicyCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: BoxDecoration(
        color: SpColors.surfaceCard,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: SpTypography.headlineMd),
          const SizedBox(height: SpTokens.space8),
          Text(
            body,
            style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
