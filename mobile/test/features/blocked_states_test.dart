import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_state_view.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/customers/customer_profile_screen.dart';
import 'package:showroom_pulse_mobile/features/customers/customers_screen.dart';
import 'package:showroom_pulse_mobile/features/home/owner_home_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/installments_screen.dart';
import 'package:showroom_pulse_mobile/features/investment/investment_screen.dart';
import 'package:showroom_pulse_mobile/features/reports/reports_screen.dart';
import 'package:showroom_pulse_mobile/features/stock/stock_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

import '../helpers/pump_app.dart';

/// Plan §B rows 4–6 on every tab: a refresh that failed (offline or for
/// another reason) keeps showing the last saved copy; only a phone with no
/// copy shows the blocked state.
void main() {
  final sample = SampleFixtures.buildOwnerWorkspace();
  final contractUid = sample.contracts.first.uid;
  final customerUid = sample.customers.first.uid;

  final screens = <String, Widget Function()>{
    'Home': () => const OwnerHomeScreen(),
    'Stock': () => const StockScreen(),
    'Installments': () => const InstallmentsScreen(),
    'Contract Detail': () => ContractDetailScreen(contractUid: contractUid),
    'Customers': () => const CustomersScreen(),
    'Customer Profile': () => CustomerProfileScreen(customerUid: customerUid),
    'Investment': () => const InvestmentScreen(),
    'Reports': () => const ReportsScreen(),
  };

  Future<MockAppController> owner(WorkspaceLoad load, {required bool cached}) async {
    final source = _Source(cached ? sample : null, load);
    final sessions = SessionStore.memory();
    await sessions.setSession(const SavedSession(ws: 'ws-1', showroom: 'Sample Motors', phoneName: 'P'));
    final c = MockAppController(
      sessions: sessions,
      pin: PinStore.memory(),
      ownerSourceFor: (s) => source,
      deleteLogin: () async {},
      signOutLogin: () async {},
      clearCache: () async {},
    );
    await c.resumeAtStart();
    await c.refreshOwner();
    return c;
  }

  final withCache = <String, WorkspaceLoad>{
    'errorRetry': Failed('500', sample),
    'offlineCached': Offline(sample),
  };
  final withoutCache = <String, (WorkspaceLoad, SyncScenario)>{
    'errorRetry': (const Failed('500', null), SyncScenario.errorRetry),
    'offlineNoCache': (const Offline(null), SyncScenario.offlineNoCache),
    'loading': (const WaitingFirstUpload(null), SyncScenario.loading),
  };

  for (final screen in screens.entries) {
    for (final row in withCache.entries) {
      testWidgets('${screen.key}: ${row.key} with a cache shows the data', (tester) async {
        late MockAppController c;
        await tester.runAsync(() async => c = await owner(row.value, cached: true));
        expect(c.syncScenario.name, row.key);
        await pumpMobileWidget(tester, controller: c, child: screen.value());
        await tester.pump();
        expect(find.byType(SpStateView), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }
    for (final row in withoutCache.entries) {
      testWidgets('${screen.key}: ${row.key} without a cache is blocked', (tester) async {
        late MockAppController c;
        await tester.runAsync(() async => c = await owner(row.value.$1, cached: false));
        expect(c.syncScenario, row.value.$2);
        await pumpMobileWidget(tester, controller: c, child: screen.value());
        await tester.pump();
        expect(find.byType(SpStateView), findsWidgets);
      });
    }
  }
}

class _Source implements WorkspaceSource {
  _Source(this.cache, this.next);
  final WorkspaceDataset? cache;
  final WorkspaceLoad next;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<WorkspaceLoad> refresh() async => next;

  @override
  Future<bool> hasNews() async => false;
}
// Authored by: Moazzam Samoo
