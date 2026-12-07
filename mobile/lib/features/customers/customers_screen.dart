import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:showroom_domain/showroom_domain.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_search_field.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/fixture_clock.dart';
import '../../data/models/customer_record.dart';
import '../../data/models/subscription_info.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late final TextEditingController _searchController;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final query = AppStateScope.read(context).currentWorkspace.customersQuery;
      _searchController = TextEditingController(text: query);
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CustomerRecord> _filterCustomers(
    List<CustomerRecord> customers,
    String query,
  ) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return customers;
    return customers.where((c) {
      return c.fullName.toLowerCase().contains(q) ||
          c.maskedPhone.toLowerCase().contains(q) ||
          c.maskedCnic.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final sync = controller.syncScenario;
    final isDeleted = sync == SyncScenario.onlineCopyDeleted ||
        (!controller.isDemo && controller.cloudPlanKind == CloudPlanKind.deleted);
    final isBlocked = sync == SyncScenario.loading ||
        sync == SyncScenario.offlineNoCache ||
        sync == SyncScenario.errorRetry ||
        isDeleted;

    final filtered = isBlocked
        ? const <CustomerRecord>[]
        : _filterCustomers(ds.customers, ws.customersQuery);
    final now = FixtureClock.now;

    return Scaffold(
      appBar: SpAppBar(
        title: 'Customers',
        subtitle: isBlocked ? ds.branchName : '${ds.branchName} · Read-only R1',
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
      body: isBlocked
          ? _buildBlocked(controller, sync, isDeleted)
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    SpTokens.space16,
                    SpTokens.space12,
                    SpTokens.space16,
                    SpTokens.space12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (sync == SyncScenario.offlineCached) ...[
                        SpStatusBanner(
                          message:
                              'Offline cached customers as of ${SpFormatters.formatShortDateTime(ws.lastUpdated)}.',
                          icon: Icons.cloud_off_rounded,
                          tone: SpBannerTone.warning,
                        ),
                        const SizedBox(height: SpTokens.space12),
                      ],
                      SpSearchField(
                        controller: _searchController,
                        hintText: 'Name, phone or masked CNIC',
                        onChanged: controller.setCustomersQuery,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(SpTokens.space16),
                            child: SpStateView.empty(
                              icon: Icons.people_outline_rounded,
                              title: ws.customersQuery.trim().isEmpty
                                  ? 'No customers yet'
                                  : 'No matching customers',
                              message: ws.customersQuery.trim().isEmpty
                                  ? 'Customers synced from your showroom Windows PC will appear here.'
                                  : 'Try searching by a different name, masked phone, or masked CNIC.',
                              actionLabel: ws.customersQuery.trim().isNotEmpty
                                  ? 'Clear Search'
                                  : null,
                              onAction: ws.customersQuery.trim().isNotEmpty
                                  ? () {
                                      _searchController.clear();
                                      controller.setCustomersQuery('');
                                    }
                                  : null,
                            ),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: SpTokens.space16,
                          ),
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final customer = filtered[index];
                            final activeEmiCount = ds.contracts
                                .where(
                                  (c) =>
                                      c.customerUid == customer.uid &&
                                      c.derivedStatus(now) !=
                                          ContractStatusEnum.completed,
                                )
                                .length;
                            return _CustomerTile(
                              customer: customer,
                              activeEmiCount: activeEmiCount,
                              onTap: () => SpWorkspaceNavigator.openCustomerProfile(
                                context,
                                customerUid: customer.uid,
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }

  Widget _buildBlocked(
    MockAppController controller,
    SyncScenario sync,
    bool isDeleted,
  ) {
    if (sync == SyncScenario.loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.loading(message: 'Loading customer directory...'),
        ),
      );
    }
    if (isDeleted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: SpStateView.empty(
            icon: Icons.cloud_off_rounded,
            title: 'Online copy deleted',
            message:
                'Customer records are unavailable until you Go Online again on your Windows PC.',
          ),
        ),
      );
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(SpTokens.space16),
        child: SpStateView.error(
          title: sync == SyncScenario.offlineNoCache
              ? 'Offline · No saved snapshot'
              : 'Unable to load customers',
          message:
              'Connect to the internet at least once to load customer records onto this phone.',
          onRetry: controller.pullToRefresh,
        ),
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({
    required this.customer,
    required this.activeEmiCount,
    required this.onTap,
  });

  final CustomerRecord customer;
  final int activeEmiCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final emiLabel = activeEmiCount == 0
        ? 'Cash buyer'
        : (activeEmiCount == 1 ? '1 active EMI' : '$activeEmiCount active EMIs');

    return Material(
      color: SpColors.white,
      child: InkWell(
        onTap: onTap,
        splashColor: SpColors.surfaceSelected,
        highlightColor: SpColors.surfaceSelected,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: SpTokens.minTouchTarget + 16,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: SpTokens.space12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: SpColors.surfaceCard,
                    shape: BoxShape.circle,
                    border: Border.all(color: SpColors.borderSubtle),
                  ),
                  child: Text(
                    customer.initials,
                    style: SpTypography.bodyStrong.copyWith(
                      color: SpColors.navy,
                    ),
                  ),
                ),
                const SizedBox(width: SpTokens.space12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(customer.fullName, style: SpTypography.bodyStrong),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        '${customer.maskedPhone} · ${customer.maskedCnic}',
                        style: SpTypography.tabular(SpTypography.labelSm),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: SpTokens.space8),
                Text(
                  emiLabel,
                  style: SpTypography.labelSm.copyWith(
                    color: activeEmiCount > 0
                        ? SpColors.navy
                        : SpColors.textSecondary,
                    fontWeight:
                        activeEmiCount > 0 ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
                const SizedBox(width: SpTokens.space4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: SpColors.textSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
