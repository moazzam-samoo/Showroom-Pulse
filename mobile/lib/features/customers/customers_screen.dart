import 'package:flutter/material.dart';

import '../../core/navigation/sp_workspace_navigator.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_formatters.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_search_field.dart';
import '../../core/widgets/sp_state_view.dart';
import '../../data/models/customer_record.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import 'customer_history.dart';
import 'customer_sync_state.dart';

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
    final digits = q.replaceAll(RegExp(r'[\s()+.\-]'), '');
    final isNumber = RegExp(r'^\d+$').hasMatch(digits);
    final matching = customers.indexed.where((entry) {
      final c = entry.$2;
      return q.isEmpty ||
          c.fullName.toLowerCase().contains(q) ||
          c.maskedPhone.contains(q) ||
          c.maskedCnic.contains(q) ||
          (isNumber && c.searchKeys.contains(digits));
    }).toList();
    matching.sort((a, b) {
      final first = a.$2.dateRegistered;
      final second = b.$2.dateRegistered;
      if (first == second) return a.$1.compareTo(b.$1);
      if (first == null) return 1;
      if (second == null) return -1;
      return second.compareTo(first);
    });
    return [for (final entry in matching) entry.$2];
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final ws = controller.currentWorkspace;
    final ds = ws.dataset;
    final isBlocked =
        !controller.showsCachedData || controller.isOnlineCopyDeleted;

    final filtered = isBlocked
        ? const <CustomerRecord>[]
        : _filterCustomers(ds.customers, ws.customersQuery);
    final now = ds.clock.now();

    return Scaffold(
      appBar: SpAppBar(
        title: 'Customers',
        subtitle: isBlocked
            ? ds.branchName
            : '${ds.branchName} · ${ds.customers.length} ${ds.customers.length == 1 ? 'customer' : 'customers'}',
        showBack: true,
      ),
      body: isBlocked
          ? CustomerBlockedView(controller: controller)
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
                      CustomerCacheBanner(controller: controller),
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
                  child: RefreshIndicator(
                    onRefresh: controller.pullToRefresh,
                    child: filtered.isEmpty
                        ? _emptyDirectory(controller)
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: SpTokens.space16,
                            ),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final customer = filtered[index];
                              final history =
                                  CustomerHistory.forCustomer(ds, customer.uid);
                              return _CustomerTile(
                                customer: customer,
                                bikeCount: history.bikeUids.length,
                                remainingPaisa:
                                    history.activeRemainingPaisa(now),
                                hasContracts: history.contracts.isNotEmpty,
                                onTap: () =>
                                    SpWorkspaceNavigator.openCustomerProfile(
                                  context,
                                  customerUid: customer.uid,
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _emptyDirectory(MockAppController controller) {
    final hasQuery =
        controller.currentWorkspace.customersQuery.trim().isNotEmpty;
    return CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: SpStateView.empty(
                icon: Icons.people_outline_rounded,
                title: hasQuery ? 'No matching customers' : 'No customers yet',
                message: hasQuery
                    ? 'Try another name, phone number, or masked CNIC.'
                    : 'Customers from your showroom computer will appear here.',
                actionLabel: hasQuery ? 'Clear Search' : null,
                onAction: hasQuery
                    ? () {
                        _searchController.clear();
                        controller.setCustomersQuery('');
                      }
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomerTile extends StatelessWidget {
  const _CustomerTile({
    required this.customer,
    required this.bikeCount,
    required this.remainingPaisa,
    required this.hasContracts,
    required this.onTap,
  });

  final CustomerRecord customer;
  final int bikeCount;
  final int remainingPaisa;
  final bool hasContracts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final emiLabel = remainingPaisa > 0
        ? '${SpFormatters.formatPkr(remainingPaisa)} remaining'
        : (hasContracts ? 'No active EMIs' : 'Cash buyer');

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
                      const SizedBox(height: SpTokens.space4),
                      Wrap(
                        spacing: SpTokens.space12,
                        children: [
                          Text(
                              '$bikeCount ${bikeCount == 1 ? 'bike' : 'bikes'}',
                              style: SpTypography.labelSm),
                          Text(emiLabel,
                              style: SpTypography.labelSm
                                  .copyWith(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: SpTokens.space8),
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
