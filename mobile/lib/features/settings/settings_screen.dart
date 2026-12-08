import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_confirm_dialog.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmSignOut(
    BuildContext context,
    MockAppController controller,
  ) async {
    if (controller.isDemo) {
      controller.exitDemo();
      Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
        SpRoutes.welcome,
        (_) => false,
      );
      return;
    }

    final confirmed = await SpConfirmDialog.show(
      context,
      title: 'Sign out?',
      message: controller.sessions.session != null
          ? 'This phone will be removed from your showroom. Pair it again from the PC.'
          : 'You can pair this phone again anytime.',
      confirmLabel: 'Sign Out',
      icon: Icons.logout_rounded,
    );
    if (!confirmed || !context.mounted) return;

    if (controller.sessions.session != null) {
      // M8: the wipe closes every screen and shows Welcome.
      await controller.releaseThisPhone();
      return;
    }
    controller.signOut();
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      SpRoutes.welcome,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final sub = controller.subscription;
    final live = controller.ownerSource != null && !controller.isDemo;

    final isPlanError = sub.kind == CloudPlanKind.expired ||
        sub.kind == CloudPlanKind.unpaid ||
        sub.kind == CloudPlanKind.deleted;
    final isPlanPositive =
        sub.kind == CloudPlanKind.active || sub.kind == CloudPlanKind.trial;
    final remainingLabel = sub.inReview ? 'In review' : sub.daysLeft > 0
        ? '${sub.daysLeft} ${sub.daysLeft == 1 ? 'day' : 'days'} left'
        : (sub.kind == CloudPlanKind.paymentPending ? 'In review' : '0 days left');

    final planBgColor = isPlanError
        ? SpColors.errorSurface
        : (isPlanPositive ? SpColors.surfaceKpiCyan : SpColors.white);
    final planBorderColor = isPlanError
        ? SpColors.errorText
        : (isPlanPositive ? SpColors.cyan : SpColors.warningText);
    final planPillFg = isPlanError
        ? SpColors.errorText
        : (isPlanPositive ? SpColors.navy : SpColors.warningText);
    final planPillBg = planPillFg.withValues(alpha: 0.12);
    final planPillBorder = planPillFg.withValues(alpha: 0.25);

    return Scaffold(
      appBar: SpAppBar(
        title: 'Settings',
        showBack: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(SpTokens.space16),
              children: [
                Container(
                  padding: const EdgeInsets.all(SpTokens.space16),
                  decoration: BoxDecoration(
                    color: SpColors.surfaceCard,
                    borderRadius: BorderRadius.circular(SpTokens.radiusCard),
                    border: Border.all(color: SpColors.borderSubtle),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: SpTokens.space8,
                        runSpacing: SpTokens.space8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ds.showroomName,
                                style: SpTypography.headlineMd,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${controller.isDemo ? 'Demo' : 'Owner'} · ${ds.branchName}',
                                style: SpTypography.labelSm.copyWith(
                                  color: SpColors.textSecondary,
                                ),
                              ),
                              if (live && ds.ownerName.isNotEmpty)
                                Text(ds.ownerName, style: SpTypography.labelSm),
                            ],
                          ),
                          SpStatusBadge(
                            label: sub.statusBadge,
                            emphasized: isPlanPositive,
                            error: isPlanError,
                          ),
                        ],
                      ),
                      const SizedBox(height: SpTokens.space12),
                      Container(
                        key: const Key('settings_plan_highlight_card'),
                        padding: const EdgeInsets.all(SpTokens.space12),
                        decoration: BoxDecoration(
                          color: planBgColor,
                          borderRadius: BorderRadius.circular(
                            SpTokens.radiusControl,
                          ),
                          border: Border.all(
                            color: planBorderColor,
                            width: 1.25,
                          ),
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            spacing: SpTokens.space8,
                            runSpacing: SpTokens.space8,
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'CLOUD PLAN',
                                    style: SpTypography.labelSm.copyWith(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color: isPlanError
                                          ? SpColors.errorText
                                          : SpColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    sub.title,
                                    style: SpTypography.labelLg.copyWith(
                                      color: SpColors.navy,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: planPillBg,
                                  borderRadius: BorderRadius.circular(
                                    SpTokens.radiusFull,
                                  ),
                                  border: Border.all(color: planPillBorder),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.schedule_rounded,
                                      size: 13,
                                      color: planPillFg,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      remainingLabel,
                                      style: SpTypography.tabular(
                                        SpTypography.labelSm.copyWith(
                                          color: planPillFg,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: SpTokens.space12),
                      _PlanDetailRow(
                        label: 'Valid until',
                        value: sub.untilText,
                        valueKey: const Key('settings_valid_until_value'),
                      ),
                      const SizedBox(height: SpTokens.space8),
                      if (sub.paymentLine case final line?) ...[
                        Text(line, style: SpTypography.bodyMd),
                        const SizedBox(height: SpTokens.space8),
                      ],
                      _PlanDetailRow(
                        label: live ? 'Phones on your plan' : 'Phones used',
                        value: live ? '${sub.phonesLimit}' : sub.phonesUsageLabel,
                        valueKey: const Key('settings_phones_used_value'),
                      ),
                      const SizedBox(height: SpTokens.space12),
                      const Divider(height: 1),
                      const SizedBox(height: SpTokens.space12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.desktop_windows_outlined,
                            size: 16,
                            color: SpColors.textSecondary,
                          ),
                          const SizedBox(width: SpTokens.space8),
                          Expanded(
                            child: Text(
                              sub.renewalGuidance,
                              style: SpTypography.labelSm.copyWith(
                                color: SpColors.navy,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (sub.bannerText != null) ...[
                  const SizedBox(height: SpTokens.space12),
                  SpStatusBanner(
                    message: sub.bannerText!,
                    icon: isPlanError
                        ? Icons.error_outline_rounded
                        : Icons.info_outline_rounded,
                    tone: isPlanError ? SpBannerTone.error : SpBannerTone.info,
                  ),
                ],
                const SizedBox(height: SpTokens.space24),
                Text(
                  'Security & Device',
                  style: SpTypography.labelSm.copyWith(
                    color: SpColors.textSecondary,
                  ),
                ),
                const SizedBox(height: SpTokens.space8),
                const Divider(height: 1),
                SpListRow(
                  title: 'App Lock',
                  subtitle: controller.isPinConfigured
                      ? (live ? 'PIN required on launch' : 'Ask for a PIN when the app opens')
                      : (live ? 'No PIN configured' : 'No PIN set'),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: SpColors.textSecondary,
                  ),
                  onTap: () => Navigator.of(
                    context,
                    rootNavigator: true,
                  ).pushNamed(SpRoutes.appLockSetup, arguments: true),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: SpColors.navy,
                  title: const Text(
                    'Payment Reminders',
                    style: SpTypography.bodyStrong,
                  ),
                  subtitle: Text(
                    'Daily morning summary',
                    style: SpTypography.labelSm.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  value: ws.dueEmiAlertsEnabled,
                  onChanged: (enabled) async {
                    final accepted = await controller.setDueEmiAlertsEnabled(enabled);
                    if (!accepted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Notifications are off for Showroom Pulse in Android settings.'),
                      ));
                    }
                  },
                ),
                const Divider(height: 1),
                SpListRow(
                  title: 'Account & Privacy',
                  subtitle: 'Saved documents & deletion',
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: SpColors.textSecondary,
                  ),
                  onTap: () => SpWorkspaceNavigator.openAccountPrivacy(context),
                ),
                const Divider(height: 1),
                SpListRow(
                  title: 'About Us',
                  subtitle: 'The app and development team',
                  trailing: const Icon(Icons.chevron_right_rounded,
                      color: SpColors.textSecondary),
                  onTap: () => Navigator.of(context, rootNavigator: true)
                      .pushNamed(SpRoutes.aboutUs),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: const BoxDecoration(
              color: SpColors.white,
              border: Border(top: BorderSide(color: SpColors.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: SpSecondaryButton(
                label: controller.isDemo ? 'Exit Demo' : 'Sign Out',
                icon: Icons.logout_rounded,
                onPressed: () => _confirmSignOut(context, controller),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PlanDetailRow extends StatelessWidget {
  const _PlanDetailRow({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: SpTypography.bodyMd.copyWith(color: SpColors.textSecondary),
        ),
        const SizedBox(width: SpTokens.space12),
        Expanded(
          child: Text(
            value,
            key: valueKey,
            textAlign: TextAlign.end,
            style: SpTypography.tabular(SpTypography.bodyStrong),
          ),
        ),
      ],
    );
  }
}
// Authored by: Moazzam Samoo
