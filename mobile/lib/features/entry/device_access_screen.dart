import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class DeviceAccessScreen extends StatefulWidget {
  const DeviceAccessScreen({
    super.key,
    this.checkDelay = const Duration(milliseconds: 160),
  });

  final Duration checkDelay;

  @override
  State<DeviceAccessScreen> createState() => _DeviceAccessScreenState();
}

class _DeviceAccessScreenState extends State<DeviceAccessScreen> {
  bool _isChecking = false;
  String? _bannerError;

  Future<void> _handleCheckStatus(MockAppController controller) async {
    if (controller.syncScenario == SyncScenario.offlineNoCache ||
        controller.syncScenario == SyncScenario.offlineCached) {
      setState(() {
        _bannerError =
            'No internet connection. Connect and check status again.';
      });
      return;
    }

    setState(() {
      _bannerError = null;
      _isChecking = true;
    });

    await Future<void>.delayed(widget.checkDelay);
    if (!mounted) return;

    controller.checkPairingStatus();
    setState(() => _isChecking = false);
  }

  void _continueToAppLock(BuildContext context, MockAppController controller) {
    controller.startOwnerSession(requireLock: controller.isPinConfigured);
    final nextRoute = controller.isPinConfigured
        ? SpRoutes.appLock
        : SpRoutes.appLockSetup;
    Navigator.of(context).pushReplacementNamed(nextRoute);
  }

  void _switchAccount(BuildContext context, MockAppController controller) {
    controller.signOut();
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      SpRoutes.signIn,
      (_) => false,
    );
  }

  void _pairAgain(BuildContext context, MockAppController controller) {
    controller.signOut();
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      SpRoutes.pairing,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final status = controller.pairingStatus;
    final phoneName = controller.pendingPhoneName;

    return Scaffold(
      appBar: SpAppBar(
        title: 'Device Access',
        showBack: Navigator.of(context).canPop(),
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_bannerError != null) ...[
                    SpStatusBanner(
                      message: _bannerError!,
                      icon: Icons.wifi_off_rounded,
                      tone: SpBannerTone.error,
                    ),
                    const SizedBox(height: SpTokens.space16),
                  ],
                  _buildHeroCard(status, phoneName),
                  const SizedBox(height: SpTokens.space16),
                  _buildDeviceSummaryCard(status, phoneName),
                ],
              ),
            ),
          ),
          _buildBottomBar(context, controller, status),
        ],
      ),
    );
  }

  Widget _buildHeroCard(PairingStatus status, String phoneName) {
    final (
      IconData icon,
      String badgeLabel,
      bool badgeEmphasized,
      bool badgeError,
      String title,
      String body,
      Color cardColor,
      Color? borderColor,
    ) = switch (status) {
      PairingStatus.approved => (
          Icons.verified_user_outlined,
          'Approved',
          true,
          false,
          'Phone approved',
          'Your showroom Windows PC allowed $phoneName. Set up or unlock App Lock to open Sample Motors.',
          SpColors.surfaceKpiCyan,
          SpColors.navy,
        ),
      PairingStatus.denied => (
          Icons.gpp_bad_outlined,
          'Denied',
          false,
          true,
          'The PC denied this phone',
          'Approval for $phoneName was declined on your branch PC. Generate a fresh code on the PC to try again.',
          SpColors.errorSurface,
          SpColors.errorText.withValues(alpha: 0.35),
        ),
      PairingStatus.revoked => (
          Icons.link_off_rounded,
          'Revoked',
          false,
          true,
          'Removed on the PC',
          '$phoneName was removed from Cloud phones on your Windows PC. In-memory owner access has been cleared.',
          SpColors.errorSurface,
          SpColors.errorText.withValues(alpha: 0.35),
        ),
      PairingStatus.waiting || PairingStatus.idle => (
          Icons.devices_outlined,
          'Pending approval',
          false,
          false,
          'Waiting for the PC to Allow',
          'On your branch PC, open Settings → Cloud → Paired phones and click Allow for $phoneName.',
          SpColors.surfaceCard,
          null,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        border: borderColor == null ? null : Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: SpColors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 24,
              color: badgeError ? SpColors.errorText : SpColors.navy,
            ),
          ),
          const SizedBox(width: SpTokens.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SpStatusBadge(
                  label: badgeLabel,
                  emphasized: badgeEmphasized,
                  error: badgeError,
                ),
                const SizedBox(height: SpTokens.space8),
                Text(title, style: SpTypography.headlineMd),
                const SizedBox(height: SpTokens.space4),
                Text(
                  body,
                  style: SpTypography.bodyMd.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeviceSummaryCard(PairingStatus status, String phoneName) {
    final statusNote = switch (status) {
      PairingStatus.approved => 'Allowed by Windows PC · 10 Dec 2026',
      PairingStatus.denied => 'Declined on Windows PC',
      PairingStatus.revoked => 'Removed on Windows PC',
      PairingStatus.waiting || PairingStatus.idle => 'Check again after clicking Allow',
    };

    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: BoxDecoration(
        color: SpColors.white,
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
        border: Border.all(color: SpColors.borderSubtle),
      ),
      child: Column(
        children: [
          _SummaryRow(label: 'Phone name', value: phoneName),
          const Divider(height: SpTokens.space24),
          const _SummaryRow(
            label: 'Showroom',
            value: 'Sample Motors · Saddar',
          ),
          const Divider(height: SpTokens.space24),
          _SummaryRow(label: 'Device status', value: statusNote),
        ],
      ),
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    MockAppController controller,
    PairingStatus status,
  ) {
    final Widget primaryButton = switch (status) {
      PairingStatus.approved => SpPrimaryButton(
          label: 'Continue to App Lock',
          onPressed: () => _continueToAppLock(context, controller),
        ),
      PairingStatus.denied => SpPrimaryButton(
          label: 'Enter New Pairing Code',
          onPressed: () => _pairAgain(context, controller),
        ),
      PairingStatus.revoked => SpPrimaryButton(
          label: 'Pair This Phone Again',
          onPressed: () => _pairAgain(context, controller),
        ),
      PairingStatus.waiting || PairingStatus.idle => SpPrimaryButton(
          label: 'Check status',
          isLoading: _isChecking,
          loadingLabel: 'Checking status...',
          onPressed: () => _handleCheckStatus(controller),
        ),
    };

    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: const BoxDecoration(
        color: SpColors.white,
        border: Border(top: BorderSide(color: SpColors.borderSubtle)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            primaryButton,
            const SizedBox(height: SpTokens.space8),
            SpSecondaryButton(
              label: 'Switch account',
              onPressed: _isChecking
                  ? null
                  : () => _switchAccount(context, controller),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
          ),
        ),
        const SizedBox(width: SpTokens.space12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: SpTypography.bodyStrong,
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
