import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_list_row.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../state/app_state_scope.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.onExitDemo});

  final VoidCallback onExitDemo;

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ds = controller.currentWorkspace.dataset;
    final badgeLabel = controller.isDemo ? 'Demo' : 'Owner';

    return Scaffold(
      appBar: SpAppBar(
        title: 'More',
        subtitle: '${ds.showroomName} · ${ds.branchName}',
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: SpTokens.space8),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpTokens.space12,
                  vertical: SpTokens.space4 + 2,
                ),
                decoration: BoxDecoration(
                  color: SpColors.white,
                  borderRadius: BorderRadius.circular(SpTokens.radiusFull),
                  border: Border.all(color: SpColors.borderSubtle),
                ),
                child: Text(
                  badgeLabel,
                  style: SpTypography.labelSm.copyWith(
                    color: SpColors.navy,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(SpTokens.space16),
        children: [
          Container(
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: BoxDecoration(
              color: SpColors.surfaceCard,
              borderRadius: BorderRadius.circular(SpTokens.radiusCard),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(ds.ownerName, style: SpTypography.headlineMd),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        '${ds.showroomName} · ${ds.branchName}',
                        style: SpTypography.bodyMd.copyWith(
                          color: SpColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: SpTokens.space8),
                SpStatusBadge(
                  label: controller.isDemo
                      ? 'Sample data'
                      : controller.subscription.title,
                  emphasized: !controller.isDemo,
                ),
              ],
            ),
          ),
          const SizedBox(height: SpTokens.space24),
          const _MoreSectionHeader(label: 'Showroom'),
          const Divider(height: 1),
          SpListRow(
            title: 'Stock',
            leading: const Icon(Icons.two_wheeler_outlined, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openStock(context),
          ),
          SpListRow(
            title: 'Installments',
            leading: const Icon(Icons.receipt_long_outlined, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openInstallments(context),
          ),
          SpListRow(
            title: 'Customers',
            leading: const Icon(Icons.people_outline_rounded, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openCustomers(context),
          ),
          SpListRow(
            title: 'Investment & Capital',
            leading: const Icon(
              Icons.account_balance_wallet_outlined,
              color: SpColors.navy,
            ),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openInvestment(context),
          ),
          const SizedBox(height: SpTokens.space24),
          const _MoreSectionHeader(label: 'App & Privacy'),
          const Divider(height: 1),
          SpListRow(
            title: 'Settings',
            leading: const Icon(Icons.settings_outlined, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openSettings(context),
          ),
          SpListRow(
            title: 'Account & Privacy',
            leading: const Icon(Icons.shield_outlined, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => SpWorkspaceNavigator.openAccountPrivacy(context),
          ),
          SpListRow(
            title: 'About Us',
            leading: const Icon(Icons.info_outline_rounded, color: SpColors.navy),
            trailing: const Icon(Icons.chevron_right_rounded,
                color: SpColors.textSecondary),
            onTap: () => Navigator.of(context, rootNavigator: true)
                .pushNamed(SpRoutes.aboutUs),
          ),
          if (controller.isDemo) ...[
            const SizedBox(height: SpTokens.space24),
            SpSecondaryButton(
              label: 'Exit Demo',
              icon: Icons.logout_rounded,
              onPressed: onExitDemo,
            ),
          ],
        ],
      ),
    );
  }
}

class _MoreSectionHeader extends StatelessWidget {
  const _MoreSectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: SpTokens.space8),
      child: Text(
        label,
        style: SpTypography.labelSm.copyWith(color: SpColors.textSecondary),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
