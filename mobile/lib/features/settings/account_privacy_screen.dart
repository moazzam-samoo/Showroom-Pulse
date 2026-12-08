import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_confirm_dialog.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/policy_links.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class AccountPrivacyScreen extends StatefulWidget {
  const AccountPrivacyScreen(
      {super.key, this.publicOnly = false, this.openUrl});

  final bool publicOnly;
  final Future<bool> Function(Uri)? openUrl;

  @override
  State<AccountPrivacyScreen> createState() => _AccountPrivacyScreenState();
}

class _AccountPrivacyScreenState extends State<AccountPrivacyScreen> {
  @override
  void initState() {
    super.initState();
    if (!widget.publicOnly) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) AppStateScope.read(context).measureCachedDocuments();
      });
    }
  }

  Future<void> _openPolicy(String url) async {
    final uri = publicPolicyUri(url);
    var opened = false;
    if (uri != null) {
      try {
        opened = await (widget.openUrl?.call(uri) ??
            launchUrl(uri, mode: LaunchMode.externalApplication));
      } catch (_) {}
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This page is currently unavailable.')));
    }
  }

  Future<void> _removePhone(MockAppController controller) async {
    final requiresPin = await controller.pin.isSet;
    if (!mounted) return;
    var pin = '';
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
              title: const Text('Remove this phone?'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'Pair this phone again from your showroom computer to restore access.'),
                if (requiresPin)
                  TextField(
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    onChanged: (value) => pin = value,
                    decoration:
                        const InputDecoration(labelText: 'App Lock PIN'),
                  ),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialog, true),
                    child: const Text('Remove this phone')),
              ],
            ));
    if (confirmed != true || !mounted) return;
    if (requiresPin && !await controller.pin.verify(pin)) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Incorrect PIN.')));
      }
      return;
    }
    if (mounted) await controller.releaseThisPhone();
  }

  Future<void> _confirmClearCache(
    BuildContext context,
    MockAppController controller,
  ) async {
    final live = controller.ownerSource != null && !controller.isDemo;
    final confirmed = await SpConfirmDialog.show(
      context,
      title: 'Clear saved documents?',
      message: live
          ? 'Remove saved report copies from this phone?'
          : 'Clear the sample documents shown on this phone?',
      confirmLabel: 'Clear Documents',
      icon: Icons.cleaning_services_outlined,
    );
    if (!confirmed || !context.mounted) return;
    try {
      await controller.clearCachedDocuments();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              live ? 'Cached documents cleared.' : 'Sample documents cleared.'),
        ));
      }
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not clear saved documents.'),
        ));
      }
    }
  }

  Future<void> _confirmAccountDeletion(
    BuildContext context,
    MockAppController controller,
  ) async {
    final confirmed = await SpConfirmDialog.show(
      context,
      title: 'Request account deletion?',
      message: 'Try the account deletion steps with a sample account.',
      confirmLabel: 'Confirm Request',
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !context.mounted) return;
    await controller.requestAccountDeletion();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.publicOnly) {
      return Scaffold(
        appBar: const SpAppBar(
          title: 'Account & Privacy',
          subtitle: 'Privacy Policy',
          showBack: true,
        ),
        body: ListView(
          padding: const EdgeInsets.all(SpTokens.space16),
          children: [
            if (publicPolicyUri(kPrivacyPageUrl) != null)
              SpSecondaryButton(
                  label: 'Open Privacy Policy',
                  onPressed: () => _openPolicy(kPrivacyPageUrl)),
            const _PolicyCard(
              title: 'What you can see on your phone',
              body:
                  'The phone app shows sales, stock, installments, and capital. Use your showroom computer to make changes.',
            ),
            const SizedBox(height: SpTokens.space12),
            const _PolicyCard(
              title: 'Private documents',
              body:
                  'Open full customer ID records, signed agreements, and bike photos on your showroom computer.',
            ),
            const SizedBox(height: SpTokens.space12),
            const _PolicyCard(
              title: 'Saved documents and account deletion',
              body:
                  'In Settings → Account & Privacy, owners can clear documents from this phone or request account deletion.',
            ),
          ],
        ),
      );
    }

    final controller = AppStateScope.of(context);
    final live = controller.ownerSource != null && !controller.isDemo;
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
                  label:
                      live ? 'Clear cached documents' : 'Clear saved documents',
                  onPressed: ws.cachedDocsMb > 0
                      ? () => _confirmClearCache(context, controller)
                      : null,
                ),
              ],
            ),
          ),
          if (live) ...[
            const SizedBox(height: SpTokens.space16),
            SpSecondaryButton(
                label: 'Privacy Policy',
                onPressed: () => _openPolicy(kPrivacyPageUrl)),
            const SizedBox(height: SpTokens.space12),
            SpSecondaryButton(
                label: 'Remove this phone',
                onPressed: () => _removePhone(controller)),
          ],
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
                  live
                      ? "Deletes your showroom's online copy. Your Windows PC keeps all its data. Done within 30 days."
                      : 'See how to request account deletion with a sample account.',
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                if (live)
                  SpPrimaryButton(
                      label: 'Request account deletion',
                      icon: Icons.delete_outline_rounded,
                      onPressed: () => _openPolicy(kDeletionPageUrl))
                else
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
              message: 'The practice request failed. Please try again.',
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
