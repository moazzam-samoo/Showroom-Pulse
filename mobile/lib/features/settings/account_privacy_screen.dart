import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_confirm_dialog.dart';
import '../../core/widgets/sp_debug_sheet.dart';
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
      title: 'Clear cached documents?',
      message:
          'Clears offline PDF previews and cached snapshots from this phone preview. Showroom accounting and tax records are unchanged.',
      confirmLabel: 'Clear Cache',
      icon: Icons.cleaning_services_outlined,
    );
    if (!confirmed || !context.mounted) return;
    controller.clearCachedDocuments();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cached documents cleared (preview).')),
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
          'Removes your Cloud sign-in and disconnects paired phones. Branch accounting and tax records stay preserved on your Windows PC.',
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
          subtitle: 'Public Privacy Policy · R1',
          showBack: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(SpTokens.space16),
          children: const [
            _PolicyCard(
              title: 'Read-only Branch Snapshots',
              body:
                  'Showroom Pulse on Android displays read-only summaries of sales, stock, installment schedules, and capital pools synced from your showroom Windows PC.',
            ),
            SizedBox(height: SpTokens.space12),
            _PolicyCard(
              title: 'Sensitive Records Stay on PC',
              body:
                  'Full customer CNICs, identity attachments, bike photos, passwords, and payment keys remain stored on your Windows PC and are never downloaded in R1.',
            ),
            SizedBox(height: SpTokens.space12),
            _PolicyCard(
              title: 'Cache & Account Deletion',
              body:
                  'Signed-in owners can clear local cached documents or request Cloud account deletion from Settings → Account & Privacy while preserving branch ledgers on Windows PC.',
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
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space16,
          SpTokens.space48,
        ),
        children: [
          const Text('Local Cache & Policy', style: SpTypography.headlineMd),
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
                        'Cached documents',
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
                  'Clears offline invoices, receipts, and customer previews stored on this phone.',
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                SpSecondaryButton(
                  label: 'Clear cached documents',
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
                  'Removes your Cloud sign-in and disconnects paired phones. Branch accounting and tax records remain retained on your showroom\'s Windows PC.',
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
              'Preview: deletion request recorded. No real account was deleted and sample accounting records remain preserved.',
          icon: Icons.check_circle_outline_rounded,
          tone: SpBannerTone.info,
        );
      case DeletionRequestState.failed:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SpStatusBanner(
              message:
                  'Could not submit deletion request (simulated failure). Please try again.',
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
