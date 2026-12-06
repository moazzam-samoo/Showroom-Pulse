import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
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

  void _openWorkspace(
    BuildContext context,
    MockAppController controller, {
    required bool offlineCached,
  }) {
    controller.setSyncScenario(
      offlineCached ? SyncScenario.offlineCached : SyncScenario.synced,
    );
    controller.startOwnerSession(requireLock: controller.isPinConfigured);
    final nextRoute = controller.isPinConfigured
        ? SpRoutes.appLock
        : SpRoutes.appLockSetup;
    Navigator.of(context).pushReplacementNamed(nextRoute);
  }

  void _retryOfflineCheck(MockAppController controller) {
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
    final hasWorkspace = scenario == WorkspaceAccessScenario.assignedSingle ||
        scenario == WorkspaceAccessScenario.offlineCached;
    final countLabel = hasWorkspace ? '1 showroom' : '0 showrooms';

    return Scaffold(
      appBar: SpAppBar(
        title: 'Choose Workspace',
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
              child: _buildBody(scenario),
            ),
          ),
          _buildBottomBar(context, controller, scenario),
        ],
      ),
    );
  }

  Widget _buildBody(WorkspaceAccessScenario scenario) {
    switch (scenario) {
      case WorkspaceAccessScenario.assignedSingle:
      case WorkspaceAccessScenario.offlineCached:
        final isOffline = scenario == WorkspaceAccessScenario.offlineCached;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isOffline) ...[
              const SpStatusBanner(
                message:
                    'Offline preview — showing cached sample snapshot for Sample Motors.',
                icon: Icons.cloud_off_rounded,
                tone: SpBannerTone.warning,
              ),
              const SizedBox(height: SpTokens.space16),
            ],
            Text(
              'Select the showroom you want to open on this phone. Single-branch owner access is active for R1.',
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
                        const Text(
                          'Sample Motors',
                          style: SpTypography.headlineMd,
                        ),
                        const SizedBox(height: SpTokens.space4),
                        Text(
                          'Saddar · Owner',
                          style: SpTypography.bodyMd.copyWith(
                            color: SpColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: SpTokens.space8),
                        Text(
                          isOffline
                              ? 'Cached snapshot · 10 Dec 2026'
                              : 'Synced · 10 Dec 2026',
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
              title: 'Offline · No saved snapshot',
              message:
                  'Connect to the internet at least once to load Sample Motors data onto this phone.',
            ),
          ],
        );

      case WorkspaceAccessScenario.revoked:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SpStatusBanner(
              message:
                  'Access to Sample Motors was removed on your Windows PC.',
              icon: Icons.block_rounded,
              tone: SpBannerTone.error,
            ),
            const SizedBox(height: SpTokens.space16),
            SpStateView.empty(
              icon: Icons.lock_person_outlined,
              title: 'No showroom access',
              message:
                  'Pair this phone again from Windows: Settings → Cloud → Pair a phone, or sign in with another owner account.',
            ),
          ],
        );
    }
  }

  Widget _buildBottomBar(
    BuildContext context,
    MockAppController controller,
    WorkspaceAccessScenario scenario,
  ) {
    final List<Widget> buttons;
    switch (scenario) {
      case WorkspaceAccessScenario.assignedSingle:
        buttons = [
          SpPrimaryButton(
            label: 'Open Sample Motors',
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
            label: 'Open Cached Snapshot',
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
          const SizedBox(height: SpTokens.space8),
          SpSecondaryButton(
            label: 'Sign In with Another Account',
            onPressed: () {
              controller.signOut();
              Navigator.of(context).pushReplacementNamed(SpRoutes.signIn);
            },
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
            label: 'Sign In Again',
            onPressed: () {
              controller.signOut();
              Navigator.of(context).pushReplacementNamed(SpRoutes.signIn);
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
          const SizedBox(height: SpTokens.space8),
          SpSecondaryButton(
            label: 'Sign In Again',
            onPressed: () {
              controller.signOut();
              Navigator.of(context).pushReplacementNamed(SpRoutes.signIn);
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
