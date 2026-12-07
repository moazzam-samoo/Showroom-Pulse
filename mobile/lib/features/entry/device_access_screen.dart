import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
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

  /// Reads the code every 3 s for 2 minutes, then every 10 s, while
  /// Pending; stops when this screen is left. No 10-minute cutoff: once the
  /// PC has the request it waits for Allow / Deny.
  Timer? _poll;
  Duration _waited = Duration.zero;
  bool _polling = false;
  static const fastFor = Duration(minutes: 2);
  static const fast = Duration(seconds: 3);
  static const slow = Duration(seconds: 10);

  @override
  void initState() {
    super.initState();
    _schedulePoll();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _schedulePoll() {
    _poll?.cancel();
    final interval = _waited < fastFor ? fast : slow;
    _poll = Timer(interval, () async {
      if (!mounted) return;
      _waited += interval;
      final controller = AppStateScope.read(context);
      if (controller.pairingStatus != PairingStatus.waiting) return;
      if (!_polling && !_isChecking) {
        _polling = true;
        await controller.checkPairingStatus();
        _polling = false;
      }
      if (mounted && controller.pairingStatus == PairingStatus.waiting) _schedulePoll();
    });
  }

  Future<void> _handleCheckStatus(MockAppController controller) async {
    setState(() {
      _bannerError = null;
      _isChecking = true;
    });

    await Future<void>.delayed(widget.checkDelay);
    if (!mounted) return;

    final error = await controller.checkPairingStatus();
    if (!mounted) return;
    setState(() {
      _isChecking = false;
      _bannerError = error;
    });
  }

  Future<void> _continueToAppLock(BuildContext context, MockAppController controller) async {
    controller.startOwnerSession(requireLock: controller.isPinConfigured);
    final nextRoute =
        controller.isPinConfigured ? SpRoutes.appLock : SpRoutes.appLockSetup;
    Navigator.of(context).pushReplacementNamed(nextRoute);
  }

  Future<void> _newCode(BuildContext context, MockAppController controller) async {
    final nav = Navigator.of(context, rootNavigator: true);
    await controller.startNewPairing();
    controller.signOut();
    nav
      ..pushNamedAndRemoveUntil(SpRoutes.welcome, (_) => false)
      ..pushNamed(SpRoutes.pairing);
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
                  _buildHeroCard(status, phoneName, controller.pairingShowroom),
                  const SizedBox(height: SpTokens.space16),
                  _buildDeviceSummaryCard(status, phoneName, controller),
                ],
              ),
            ),
          ),
          _buildBottomBar(context, controller, status),
        ],
      ),
    );
  }

  Widget _buildHeroCard(PairingStatus status, String phoneName, String? showroom) {
    final place = (showroom == null || showroom.isEmpty) ? 'your showroom' : showroom;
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
          'Your showroom Windows PC allowed $phoneName. Set up or unlock App Lock to open $place.',
          SpColors.surfaceKpiCyan,
          SpColors.navy,
        ),
      PairingStatus.denied => (
          Icons.gpp_bad_outlined,
          'Denied',
          false,
          true,
          'The PC denied this phone',
          'Approval for $phoneName was declined on your branch PC. Make a new code on the PC to try again.',
          SpColors.errorSurface,
          SpColors.errorText.withValues(alpha: 0.35),
        ),
      PairingStatus.revoked => (
          Icons.link_off_rounded,
          'Phone removed',
          false,
          true,
          'Removed on the PC',
          '$phoneName was removed from Cloud phones on your Windows PC. In-memory owner access has been cleared.',
          SpColors.errorSurface,
          SpColors.errorText.withValues(alpha: 0.35),
        ),
      PairingStatus.closed => (
          Icons.timer_off_outlined,
          'Closed',
          false,
          true,
          'Pairing closed',
          MockAppController.closedText,
          SpColors.errorSurface,
          SpColors.errorText.withValues(alpha: 0.35),
        ),
      PairingStatus.waiting || PairingStatus.idle => (
          Icons.devices_outlined,
          'Pending approval',
          false,
          false,
          'Waiting for the PC to Allow',
          'On your PC\'s Pair a phone screen, click Allow for $phoneName. This screen updates by itself.',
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

  Widget _buildDeviceSummaryCard(
    PairingStatus status,
    String phoneName,
    MockAppController controller,
  ) {
    final at = controller.pairedAt;
    final statusNote = switch (status) {
      PairingStatus.approved => at == null
          ? 'Allowed by Windows PC'
          : 'Allowed by Windows PC · ${SpFormatters.formatShortDateTime(at)}',
      PairingStatus.denied => 'Declined on Windows PC',
      PairingStatus.revoked => 'Removed on Windows PC',
      PairingStatus.closed => 'Closed on Windows PC',
      PairingStatus.waiting ||
      PairingStatus.idle =>
        'Waiting for the PC to Allow',
    };
    final showroom = controller.pairingShowroom;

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
          _SummaryRow(
            label: 'Showroom',
            value: (showroom == null || showroom.isEmpty) ? '—' : showroom,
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
      PairingStatus.denied || PairingStatus.closed => SpPrimaryButton(
          label: 'Enter New Pairing Code',
          onPressed: () => _newCode(context, controller),
        ),
      PairingStatus.revoked => SpPrimaryButton(
          label: 'Pair This Phone Again',
          onPressed: () => _newCode(context, controller),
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
          children: [primaryButton],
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
