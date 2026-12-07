import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/fixtures/sample_fixtures.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../navigation/sp_routes.dart';
import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';
import 'sp_bottom_sheet.dart';
import 'sp_buttons.dart';

class SpDebugSheet {
  static Future<void> show(BuildContext context) async {
    if (!kDebugMode) return;
    await SpBottomSheet.show<void>(
      context,
      builder: (_) => const _DebugScenarioSheetBody(),
    );
  }
}

class _DebugScenarioSheetBody extends StatelessWidget {
  const _DebugScenarioSheetBody();

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    return Padding(
      padding: const EdgeInsets.all(SpTokens.space16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.tune_rounded, color: SpColors.navy),
                const SizedBox(width: SpTokens.space8),
                const Expanded(
                  child: Text(
                    'Preview Scenarios (Debug)',
                    style: SpTypography.headlineMd,
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, color: SpColors.navy),
                ),
              ],
            ),
            const SizedBox(height: SpTokens.space12),
            const Text('Startup Scenario (Splash)', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                for (final s in StartupScenario.values)
                  ChoiceChip(
                    label: Text(s.name),
                    selected: controller.startupScenario == s,
                    onSelected: (_) => controller.setStartupScenario(s),
                  ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Session Mode', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                ChoiceChip(
                  label: const Text('Owner'),
                  selected: controller.isOwner,
                  onSelected: (_) => controller.startOwnerSession(),
                ),
                ChoiceChip(
                  label: const Text('Demo'),
                  selected: controller.isDemo,
                  onSelected: (_) => controller.startDemo(),
                ),
                ChoiceChip(
                  label: const Text('Signed Out'),
                  selected: controller.sessionMode == SessionMode.signedOut,
                  onSelected: (_) => controller.signOut(),
                ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Sync & Connectivity', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                for (final s in SyncScenario.values)
                  ChoiceChip(
                    label: Text(s.name),
                    selected: controller.syncScenario == s,
                    onSelected: (_) => controller.setSyncScenario(s),
                  ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Cloud Plan State', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                for (final k in CloudPlanKind.values)
                  ChoiceChip(
                    label: Text(k.name),
                    selected: controller.cloudPlanKind == k,
                    onSelected: (_) => controller.setCloudPlanKind(k),
                  ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Workspace Scenario (08)', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                for (final s in WorkspaceAccessScenario.values)
                  ChoiceChip(
                    label: Text(s.name),
                    selected: controller.workspaceScenario == s,
                    onSelected: (_) => controller.setWorkspaceScenario(s),
                  ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Pairing Status (09)', style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                for (final p in PairingStatus.values)
                  ChoiceChip(
                    label: Text(p.name),
                    selected: controller.pairingStatus == p,
                    onSelected: (_) => controller.setPairingStatus(p),
                  ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            const Text('Quick Jump (Entry Screens)',
                style: SpTypography.bodyStrong),
            const SizedBox(height: SpTokens.space8),
            Wrap(
              spacing: SpTokens.space8,
              runSpacing: SpTokens.space8,
              children: [
                ActionChip(
                  label: const Text('08 Workspace'),
                  onPressed: () {
                    final rootNav = Navigator.of(context, rootNavigator: true);
                    Navigator.of(context).pop();
                    rootNav.pushNamed(SpRoutes.workspace);
                  },
                ),
                ActionChip(
                  label: const Text('09 Device Access'),
                  onPressed: () {
                    final rootNav = Navigator.of(context, rootNavigator: true);
                    Navigator.of(context).pop();
                    rootNav.pushNamed(SpRoutes.deviceAccess);
                  },
                ),
                ActionChip(
                  label: const Text('10 Setup'),
                  onPressed: () {
                    final rootNav = Navigator.of(context, rootNavigator: true);
                    Navigator.of(context).pop();
                    rootNav.pushNamed(SpRoutes.appLockSetup);
                  },
                ),
                ActionChip(
                  label: const Text('10 Lock'),
                  onPressed: () {
                    if (!controller.isPinConfigured) {
                      controller.configurePin(
                        SampleFixtures.defaultReturningPin,
                      );
                    }
                    controller.startOwnerSession(requireLock: true);
                    controller.lockNow();
                    final rootNav = Navigator.of(context, rootNavigator: true);
                    Navigator.of(context).pop();
                    rootNav.pushNamed(SpRoutes.appLock);
                  },
                ),
              ],
            ),
            const SizedBox(height: SpTokens.space16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Simulate empty alerts (12)'),
              value: controller.simulateEmptyAlerts,
              onChanged: controller.setSimulateEmptyAlerts,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Simulate PDF save failure'),
              value: controller.simulatePdfSaveFailure,
              onChanged: controller.setSimulatePdfSaveFailure,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Simulate deletion request failure'),
              value: controller.simulateDeletionFailure,
              onChanged: controller.setSimulateDeletionFailure,
            ),
            const SizedBox(height: SpTokens.space12),
            Container(
              padding: const EdgeInsets.all(SpTokens.space12),
              decoration: BoxDecoration(
                color: SpColors.surfaceCard,
                borderRadius: BorderRadius.circular(SpTokens.radiusCard),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Sample QA Credentials & Codes',
                      style: SpTypography.bodyStrong),
                  SizedBox(height: SpTokens.space4),
                  Text(
                    'Owner: owner@samplemotors.example.test / DemoPass123!\n'
                    'Unassigned: unassigned@samplemotors.example.test\n'
                    'Pending: pending@samplemotors.example.test\n'
                    'Codes: 482910 (valid), 111222 (expired), 222333 (used), 333444 (limit), 444555 (deny)\n'
                    'Returning PIN: 1234',
                    style: SpTypography.labelSm,
                  ),
                ],
              ),
            ),
            const SizedBox(height: SpTokens.space12),
            SpPrimaryButton(
              label: 'Replay Splash',
              onPressed: () {
                final rootNav = Navigator.of(context, rootNavigator: true);
                Navigator.of(context).pop();
                rootNav.pushNamedAndRemoveUntil(SpRoutes.splash, (_) => false);
              },
            ),
            const SizedBox(height: SpTokens.space8),
            SpSecondaryButton(
              label: 'Done',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
