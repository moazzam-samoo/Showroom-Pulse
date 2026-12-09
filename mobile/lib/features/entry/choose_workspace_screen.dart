import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class ChooseWorkspaceScreen extends StatefulWidget {
  const ChooseWorkspaceScreen({super.key});

  @override
  State<ChooseWorkspaceScreen> createState() => _ChooseWorkspaceScreenState();
}

class _ChooseWorkspaceScreenState extends State<ChooseWorkspaceScreen> {
  String? _retryMessage;

  bool get _real => AppStateScope.read(context).ownerSource != null;

  @override
  void initState() {
    super.initState();
    // Shown while the paired showroom's first pull has not finished.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final c = AppStateScope.read(context);
      if (c.ownerSource != null && !c.ownerHasCopy) c.firstPull();
    });
  }

  void _openWorkspace(
    BuildContext context,
    MockAppController controller, {
    required bool offlineCached,
  }) {
    if (_real) {
      controller.startOwnerSession(requireLock: false);
      Navigator.of(context).pushNamedAndRemoveUntil(SpRoutes.shell, (_) => false);
      return;
    }
    controller.setSyncScenario(
      offlineCached ? SyncScenario.offlineCached : SyncScenario.synced,
    );
    controller.startOwnerSession(requireLock: controller.isPinConfigured);
    final nextRoute = controller.isPinConfigured
        ? SpRoutes.appLock
        : SpRoutes.appLockSetup;
    Navigator.of(context).pushReplacementNamed(nextRoute);
  }

  Future<void> _retryOfflineCheck(MockAppController controller) async {
    if (_real) {
      setState(() => _retryMessage = null);
      await controller.firstPull();
      if (!mounted) return;
      if (!controller.ownerHasCopy) {
        setState(() => _retryMessage = 'Still offline. Connect to the internet and try again.');
      }
      return;
    }
    if (controller.workspaceScenario == WorkspaceAccessScenario.offlineNoCache) {
      setState(() {
        _retryMessage = 'Still offline. Connect to the internet and try again.';
      });
    } else {
      setState(() => _retryMessage = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final scenario = controller.workspaceScenario;
    final saved = controller.savedSession;
    final name = saved?.showroom ??
        (controller.useOwnerFixtures ? controller.currentWorkspace.showroomName : 'Your showroom');
    if (controller.ownerLoading || (_real && !controller.ownerHasCopy && scenario != WorkspaceAccessScenario.offlineNoCache)) {
      return Scaffold(
        appBar: const SpAppBar(title: 'Choose Showroom'),
        body: SpStateView.loading(message: 'Loading $name data...'),
      );
    }
    final hasWorkspace = scenario == WorkspaceAccessScenario.assignedSingle ||
        scenario == WorkspaceAccessScenario.offlineCached;
    final countLabel = hasWorkspace ? '1 showroom' : '0 showrooms';

    return Scaffold(
      appBar: SpAppBar(
        title: 'Choose Showroom',
        showBack: Navigator.of(context).canPop(),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: SpTokens.space8),
              child: Text(
                countLabel,
                style: SpTypography.labelSm.copyWith(
                  color: SpColors.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: _buildBody(scenario, controller, name),
            ),
          ),
          _buildBottomBar(context, controller, scenario, name),
        ],
      ),
    );
  }

  Widget _buildBody(WorkspaceAccessScenario scenario, MockAppController controller, String name) {
    final real = !controller.useOwnerFixtures || controller.savedSession != null;
    final seen = controller.ownerHeartbeat?.pcSeenAt;
    switch (scenario) {
      case WorkspaceAccessScenario.assignedSingle:
      case WorkspaceAccessScenario.offlineCached:
        final isOffline = scenario == WorkspaceAccessScenario.offlineCached;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isOffline) ...[
              SpStatusBanner(
                message:
                    'Offline. Showing saved information for $name.',
                icon: Icons.cloud_off_rounded,
                tone: SpBannerTone.warning,
              ),
              const SizedBox(height: SpTokens.space16),
            ],
            Text(
              'Choose the showroom you want to open.',
              style: SpTypography.bodyMd.copyWith(
                color: SpColors.textSecondary,
              ),
            ),
            const SizedBox(height: SpTokens.space16),
            Container(
              padding: const EdgeInsets.all(SpTokens.space16),
              decoration: BoxDecoration(
                color: SpColors.surfaceKpiCyan,
                borderRadius: BorderRadius.circular(SpTokens.radiusCard),
                border: Border.all(color: SpColors.navy, width: 1.5),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: SpTypography.headlineMd,
                        ),
                        const SizedBox(height: SpTokens.space4),
                        Text(
                          real ? 'Main branch · Owner' : 'Saddar · Owner',
                          style: SpTypography.bodyMd.copyWith(
                            color: SpColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: SpTokens.space8),
                        Text(
                          real
                              ? '${isOffline ? 'Cached snapshot' : 'Synced'}'
                                  '${seen == null ? '' : ' · ${SpFormatters.formatShortDateTime(seen)}'}'
                              : isOffline
                                  ? 'Saved on 10 Dec 2026'
                                  : 'Updated · 10 Dec 2026',
                          style: SpTypography.labelSm.copyWith(
                            color: SpColors.navy,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: SpTokens.space12),
                  const Icon(
                    Icons.check_circle_rounded,
                    color: SpColors.navy,
                    size: 26,
                  ),
                ],
              ),
            ),
          ],
        );

      case WorkspaceAccessScenario.unassigned:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SpStateView.empty(
              icon: Icons.store_mall_directory_outlined,
              title: 'Not connected yet',
              message:
                  'This owner account is not linked to a showroom yet. On your branch PC, open Windows: Settings → Cloud → Pair a phone.',
            ),
          ],
        );

      case WorkspaceAccessScenario.offlineNoCache:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_retryMessage != null) ...[
              SpStatusBanner(
                message: _retryMessage!,
                icon: Icons.wifi_off_rounded,
                tone: SpBannerTone.error,
              ),
              const SizedBox(height: SpTokens.space16),
            ],
            SpStateView.empty(
              icon: Icons.cloud_off_rounded,
              title: 'Offline: No saved data',
              message:
                  'Connect to the internet at least once to load $name data onto this phone.',
            ),
          ],
        );

      case WorkspaceAccessScenario.revoked:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SpStatusBanner(
              message:
                  'Access to $name was removed on your Windows PC.',
              icon: Icons.block_rounded,
              tone: SpBannerTone.error,
            ),
            const SizedBox(height: SpTokens.space16),
            SpStateView.empty(
              icon: Icons.lock_person_outlined,
              title: 'No showroom access',
              message:
                  'Pair this phone again from Windows: Settings → Cloud → Pair a phone, then enter the new code.',
            ),
          ],
        );
    }
  }

  Widget _buildBottomBar(
    BuildContext context,
    MockAppController controller,
    WorkspaceAccessScenario scenario,
    String name,
  ) {
    final List<Widget> buttons;
    switch (scenario) {
      case WorkspaceAccessScenario.assignedSingle:
        buttons = [
          SpPrimaryButton(
            label: 'Open $name',
            onPressed: () =>
                _openWorkspace(context, controller, offlineCached: false),
          ),
          const SizedBox(height: SpTokens.space8),
          Center(
            child: SpTextAction(
              label: 'Not connected yet? Enter pairing code',
              underlined: true,
              onPressed: () =>
                  Navigator.of(context).pushReplacementNamed(SpRoutes.pairing),
            ),
          ),
        ];
      case WorkspaceAccessScenario.offlineCached:
        buttons = [
          SpPrimaryButton(
            label: 'Open Saved Showroom',
            onPressed: () =>
                _openWorkspace(context, controller, offlineCached: true),
          ),
          const SizedBox(height: SpTokens.space8),
          Center(
            child: SpTextAction(
              label: 'Not connected yet? Enter pairing code',
              underlined: true,
              onPressed: () =>
                  Navigator.of(context).pushReplacementNamed(SpRoutes.pairing),
            ),
          ),
        ];
      case WorkspaceAccessScenario.unassigned:
        buttons = [
          SpPrimaryButton(
            label: 'Enter Pairing Code',
            onPressed: () =>
                Navigator.of(context).pushReplacementNamed(SpRoutes.pairing),
          ),

        ];
      case WorkspaceAccessScenario.offlineNoCache:
        buttons = [
          SpPrimaryButton(
            label: 'Retry Check',
            onPressed: () => _retryOfflineCheck(controller),
          ),
          const SizedBox(height: SpTokens.space8),
          SpSecondaryButton(
            label: 'Enter Pairing Code',
            onPressed: () async {
              final nav = Navigator.of(context, rootNavigator: true);
              if (controller.sessions.session != null) {
                // Pairing again: this phone's slot is released first (M8),
                // so the PC never shows it twice. The wipe ends on Welcome.
                await controller.releaseThisPhone();
                nav.pushNamed(SpRoutes.pairing);
                return;
              }
              controller.signOut();
              nav.pushReplacementNamed(SpRoutes.pairing);
            },
          ),
        ];
      case WorkspaceAccessScenario.revoked:
        buttons = [
          SpPrimaryButton(
            label: 'Enter Pairing Code',
            onPressed: () {
              controller.signOut();
              Navigator.of(context).pushReplacementNamed(SpRoutes.pairing);
            },
          ),
        ];
    }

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
          children: buttons,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
