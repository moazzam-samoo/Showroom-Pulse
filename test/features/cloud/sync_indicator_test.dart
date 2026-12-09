import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/sync_indicator.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/pump.dart';

/// The sidebar's sync indicator: Synced, Offline, Needs attention.
void main() {
  late CloudSyncService s;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    s = CloudSyncService(
        publish: (_) async {
          return const PublishRun(status: PublishStatus.synced);
        },
        every: null);
  });
  tearDown(Get.reset);

  testWidgets('nothing shows when the service is not there or the PC is not online', (tester) async {
    await pumpWidgetInApp(tester, const SyncIndicator());
    expect(find.byType(Icon), findsNothing);
    Get.put(s);
    await pumpWidgetInApp(tester, const SyncIndicator());
    expect(find.byType(Icon), findsNothing);
  });

  testWidgets('each state has its own icon and words; tapping syncs now', (tester) async {
    Get.put(s);
    await pumpWidgetInApp(tester, const SyncIndicator(expanded: true));
    for (final (state, label, icon) in [
      (SyncIndicatorState.synced, 'Synced', Icons.cloud_done),
      (SyncIndicatorState.offline, 'Offline', Icons.cloud_off),
      (SyncIndicatorState.needsAttention, 'Needs attention', Icons.error_outline),
    ]) {
      s.state.value = state;
      s.message.value = state == SyncIndicatorState.needsAttention ? 'Sign in again' : '';
      await tester.pump();
      expect(find.text(label), findsOneWidget);
      expect(find.byIcon(icon), findsOneWidget);
    }
    expect(find.text('Sign in again'), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud.syncIndicator')));
    await tester.pump();
    expect(s.state.value, SyncIndicatorState.hidden, reason: 'not online: the tap ran a sync that hid it');
  });

  testWidgets('compact (sidebar): an icon with the words in a tooltip', (tester) async {
    Get.put(s);
    s.state.value = SyncIndicatorState.offline;
    s.message.value = 'No internet.';
    await pumpWidgetInApp(tester, const SyncIndicator());
    expect(find.byIcon(Icons.cloud_off), findsOneWidget);
    expect(find.text('Offline'), findsNothing);
    final tip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tip.message, contains('No internet.'));
  });
  group('Dashboard chip: state, last sync time and Sync now', () {
    testWidgets('hidden when the PC is not online', (tester) async {
      Get.put(s);
      await pumpWidgetInApp(tester, const SyncStatusChip());
      expect(find.byKey(const Key('dashboard.syncNow')), findsNothing);
    });

    testWidgets('Synced with the time; the button syncs by hand; busy while syncing', (tester) async {
      Get.put(s);
      s.state.value = SyncIndicatorState.synced;
      s.lastSynced.value = DateTime.now().copyWith(hour: 15, minute: 42);
      await pumpWidgetInApp(tester, const SyncStatusChip());
      expect(find.text('Synced · 3:42 PM'), findsOneWidget);

      s.lastSynced.value = DateTime(2026, 12, 1, 9, 5);
      await tester.pump();
      expect(find.text('Synced · 1 Dec, 9:05 AM'), findsOneWidget);

      s.state.value = SyncIndicatorState.syncing;
      await tester.pump();
      expect(find.text('Syncing…'), findsOneWidget);
      expect(tester.widget<IconButton>(find.byKey(const Key('dashboard.syncNow'))).onPressed, isNull);

      s.state.value = SyncIndicatorState.offline;
      await tester.pump();
      expect(find.text('Offline · 1 Dec, 9:05 AM'), findsOneWidget);
      await tester.tap(find.byKey(const Key('dashboard.syncNow')));
      await tester.pump();
      expect(s.state.value, SyncIndicatorState.hidden, reason: 'the button ran a sync');
    });
  });
}
// Authored by: Moazzam Samoo
