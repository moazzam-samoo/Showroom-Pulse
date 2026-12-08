import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/stock/bike_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/stock/stock_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';
import '../../helpers/pump_app.dart';

void main() {
  final heartbeat = Heartbeat(pcSeenAt: AppClock.fixture.now());
  WorkspaceDataset dataset(List<SyncRecord> bikes) => RecordMapper.toDataset(
        [RecordSamples.settings(), ...bikes],
        workspace: 'ws-stock',
        heartbeat: heartbeat,
      );
  final available = RecordSamples.bike('one');
  final used = RecordSamples.bike(
    'two',
    maker: 'Suzuki',
    variant: 'GS150',
    condition: 'usedBike',
  );
  final sold =
      RecordSamples.bike('three', status: 'sold', condition: 'usedBike');
  final inventory = dataset([available, used, sold]);

  late _StockSource source;
  Future<MockAppController> owner(
      WidgetTester tester, WorkspaceDataset? cache) async {
    late MockAppController controller;
    await tester.runAsync(() async {
      source = _StockSource(cache);
      final sessions = SessionStore.memory();
      await sessions.setSession(const SavedSession(
        ws: 'ws-stock',
        showroom: 'Parity Motors',
        phoneName: 'Test phone',
      ));
      controller = MockAppController(
        sessions: sessions,
        pin: PinStore.memory(),
        ownerSourceFor: (_) => source,
      );
      await controller.resumeAtStart();
    });
    addTearDown(controller.dispose);
    return controller;
  }

  testWidgets('status pill counts match the Windows parity fixture',
      (tester) async {
    final rows = jsonDecode(
            File('../test/fixtures/parity/records.json').readAsStringSync())
        as List;
    final records = [
      for (final row in rows.where((row) => row['type'] == 'bike'))
        SyncRecord(
          type: 'bike',
          uid: row['uid'] as String,
          branchId: row['branchId'] as String,
          deleted: row['deleted'] as bool,
          data: (row['data'] as Map).cast<String, Object?>(),
        ),
    ];
    final controller = await owner(tester, dataset(records));
    await pumpMobileWidget(tester,
        controller: controller, child: const StockScreen());

    final live = records.where((record) => !record.deleted);
    expect(find.text('All (${live.length})'), findsOneWidget);
    for (final label in ['Available', 'Installment', 'Sold']) {
      final count = live
          .where((record) => record.data['status'] == label.toLowerCase())
          .length;
      expect(find.text('$label ($count)'), findsOneWidget);
    }
  });

  testWidgets('status and condition combine, with year and colour on the tile',
      (tester) async {
    final controller = await owner(tester, inventory);
    await pumpMobileWidget(tester,
        controller: controller, child: const StockScreen());
    await tester.tap(find.text('Available (2)'));
    await tester.tap(find.text('Used').first);
    await tester.pump();

    expect(find.textContaining('Suzuki GS150'), findsOneWidget);
    expect(find.textContaining('2026 · Red'), findsOneWidget);
    expect(find.textContaining('Honda CG125'), findsNothing);
  });

  testWidgets(
      'search matches engine, chassis, maker and variant regardless of case',
      (tester) async {
    final controller = await owner(tester, inventory);
    await pumpMobileWidget(tester,
        controller: controller, child: const StockScreen());

    for (final query in ['e-TWO', 'c-TWO', 'suZUK', 'gs15']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump();
      expect(find.textContaining('Suzuki GS150'), findsOneWidget);
      expect(find.textContaining('Honda CG125'), findsNothing);
    }
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump();
    expect(find.text('No matching bikes'), findsOneWidget);
    await tester.tap(find.text('Reset Filters'));
    await tester.pump();
    expect(find.text('All (3)'), findsOneWidget);
    expect(find.textContaining('Honda CG125'), findsWidgets);
  });

  testWidgets(
      'pull refresh moves a sold bike and preserves the current filters',
      (tester) async {
    final controller = await owner(tester, inventory);
    await pumpMobileWidget(tester,
        controller: controller, child: const StockScreen());
    await tester.tap(find.text('Available (2)'));
    await tester.tap(find.text('Used').first);
    await tester.enterText(find.byType(TextField), 'Suzuki');
    await tester.pump();
    expect(find.textContaining('Suzuki GS150'), findsOneWidget);

    source.next = Loaded(
        dataset([
          available,
          RecordSamples.rec('bike', used.uid, {...used.data, 'status': 'sold'}),
          sold,
        ]),
        heartbeat,
        null);
    await tester.drag(find.byType(ListView), const Offset(0, 380));
    await tester.pumpAndSettle();

    expect(source.refreshes, 1);
    expect(find.text('Available (1)'), findsOneWidget);
    expect(find.text('Sold (2)'), findsOneWidget);
    expect(find.text('No matching bikes'), findsOneWidget);
    expect(find.text('Suzuki'), findsOneWidget);
    final soldPill = find.text('Sold (2)');
    await tester.ensureVisible(soldPill);
    await tester.tap(soldPill);
    await tester.pump();
    expect(find.textContaining('Suzuki GS150'), findsOneWidget);
  });

  group('papers summary', () {
    final cases = <String, Map<String, Object?>>{
      'Dealer papers collected': {'dealerPapersPromisedDate': '2026-12-08'},
      'Dealer papers pending': {'isDealerPapersCollected': false},
      'Dealer papers due 12 Dec 2026': {
        'isDealerPapersCollected': false,
        'dealerPapersPromisedDate': '2026-12-12',
      },
      'Dealer papers overdue since 09 Dec 2026': {
        'isDealerPapersCollected': false,
        'dealerPapersPromisedDate': '2026-12-09',
      },
      'Dealer papers collected · Customer papers delivered': {
        'status': 'sold',
        'isCustomerPapersDelivered': true,
        'customerPapersPromisedDate': '2026-12-08',
      },
      'Dealer papers collected · Customer papers pending': {
        'status': 'installment'
      },
      'Dealer papers collected · Customer papers due 12 Dec 2026': {
        'status': 'installment',
        'customerPapersPromisedDate': '2026-12-12',
      },
      'Dealer papers collected · Customer papers overdue since 09 Dec 2026': {
        'status': 'sold',
        'customerPapersPromisedDate': '2026-12-09',
      },
    };
    for (final entry in cases.entries) {
      test(entry.key, () {
        final bike = RecordSamples.rec(
            'bike', 'papers', {...available.data, ...entry.value});
        expect(dataset([bike]).bikes.single.papersSummary, entry.key);
      });
    }
  });

  testWidgets(
      'detail shows synced asking price, purchase cost, registration and papers',
      (tester) async {
    final bike = RecordSamples.rec(
        'bike', sold.uid, {...sold.data, 'registrationNumber': 'ABC-123'});
    final controller = await owner(tester, dataset([bike]));
    await pumpMobileWidget(tester,
        controller: controller, child: BikeDetailScreen(bikeUid: bike.uid));

    expect(find.text('Rs 3,00,000'), findsOneWidget);
    expect(find.text('Rs 2,50,000'), findsOneWidget);
    expect(
        find.text(
            'ABC-123 · Dealer papers collected · Customer papers pending'),
        findsOneWidget);
  });

  testWidgets(
      'a bike removed by the next pull shows Bike not found on the open detail',
      (tester) async {
    final controller = await owner(tester, inventory);
    await pumpMobileWidget(tester,
        controller: controller,
        child: BikeDetailScreen(bikeUid: available.uid));
    expect(find.text('Asking Price'), findsOneWidget);

    final removed =
        RecordSamples.rec('bike', available.uid, const {}, deleted: true);
    source.next =
        Loaded(dataset([available, used, sold, removed]), heartbeat, null);
    await tester.drag(find.byType(ListView), const Offset(0, 380));
    await tester.pumpAndSettle();

    expect(find.text('Bike not found'), findsOneWidget);
    expect(find.text('Asking Price'), findsNothing);
  });

  testWidgets('offline with saved data keeps prices visible on both screens',
      (tester) async {
    final controller = await owner(tester, inventory);
    source.next = Offline(inventory);
    await tester.runAsync(controller.refreshOwner);
    await pumpMobileWidget(tester,
        controller: controller, child: const StockScreen());
    expect(find.textContaining('Offline. Showing saved stock'), findsOneWidget);
    expect(find.text('All (3)'), findsOneWidget);

    await pumpMobileWidget(tester,
        controller: controller,
        child: BikeDetailScreen(bikeUid: available.uid));
    expect(find.textContaining('Offline. Showing saved stock'), findsOneWidget);
    expect(find.text('Asking Price'), findsOneWidget);
  });

  testWidgets(
      'loading and offline without a copy do not say the bike was deleted',
      (tester) async {
    final controller = await owner(tester, null);
    await pumpMobileWidget(tester,
        controller: controller,
        child: BikeDetailScreen(bikeUid: available.uid));
    expect(find.text('Loading stock...'), findsOneWidget);
    source.next = const Offline(null);
    await tester.runAsync(controller.refreshOwner);
    await tester.pump();
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Bike not found'), findsNothing);
  });
}

class _StockSource implements WorkspaceSource {
  _StockSource(this.cache);

  final WorkspaceDataset? cache;
  late WorkspaceLoad next;
  int refreshes = 0;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<bool> hasNews() async => false;

  @override
  Future<WorkspaceLoad> refresh() async {
    refreshes++;
    return next;
  }
}
// Authored by: Moazzam Samoo
