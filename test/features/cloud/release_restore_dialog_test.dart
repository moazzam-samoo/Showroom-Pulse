import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_sync_service.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/release_restore_dialog.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/sync_indicator.dart';
import 'package:tahir_showroom/app/features/sync/domain/publisher.dart';

import '../../helpers/pump.dart';

/// After a backup or checkpoint restore or a factory reset, nothing goes
/// online until the owner says so (plan §4.6, "Release after restore").
void main() {
  late List<PublishRun> runs;
  late int released;
  late CloudSyncService sync;

  Future<void> heldBy(String reason) async {
    SharedPreferences.setMockInitialValues({
      CloudAccount.workspaceKey: 'ws-1',
      CloudAccount.uploadApprovedKey: 'ws-1',
    });
    runs = [PublishRun(status: PublishStatus.heldAfterRestore, holdReason: reason)];
    released = 0;
    sync = Get.put(CloudSyncService(
      publish: (_) async =>
          runs.isNotEmpty ? runs.removeAt(0) : const PublishRun(published: 2, status: PublishStatus.synced),
      every: null,
      releaseHold: () async => released++,
    ));
    await sync.syncNow();
  }

  tearDown(Get.reset);

  Future<void> open(WidgetTester tester) async {
    await pumpWidgetInApp(tester, const SizedBox());
    ReleaseRestoreDialog.show();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('backup restore: what happens if sent, and that the PC data is not changed', (tester) async {
    await tester.runAsync(() => heldBy('backup restore'));
    await open(tester);
    expect(find.text('Send this restored data online?'), findsOneWidget);
    expect(find.textContaining('restored from a backup'), findsOneWidget);
    expect(find.textContaining('removed online'), findsOneWidget);
    expect(find.textContaining('not changed'), findsOneWidget);
  });

  testWidgets('Not now: nothing sent, still held', (tester) async {
    await tester.runAsync(() => heldBy('checkpoint restore'));
    await open(tester);
    expect(find.textContaining('checkpoint'), findsWidgets);
    await tester.tap(find.byKey(const Key('cloud.releaseLater')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ReleaseRestoreDialog), findsNothing);
    expect((released, sync.held.value), (0, 'checkpoint restore'));
  });

  testWidgets('Send: released, sent, Synced', (tester) async {
    await tester.runAsync(() => heldBy('backup restore'));
    await open(tester);
    await tester.tap(find.byKey(const Key('cloud.releaseSend')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 400));
    expect(released, 1);
    expect(sync.state.value, SyncIndicatorState.synced);
    expect(find.byType(ReleaseRestoreDialog), findsNothing);
  });

  testWidgets('factory reset: a plain warning that the online copy will be emptied', (tester) async {
    await tester.runAsync(() => heldBy('factory reset'));
    await open(tester);
    expect(find.textContaining('empty'), findsWidgets);
    expect(find.text('Empty the online copy'), findsOneWidget);
  });

  testWidgets('the sync indicator opens it while held (instead of syncing)', (tester) async {
    await tester.runAsync(() => heldBy('backup restore'));
    await pumpWidgetInApp(tester, const SyncIndicator());
    await tester.tap(find.byKey(const Key('cloud.syncIndicator')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ReleaseRestoreDialog), findsOneWidget);
  });

  testWidgets('opens by itself once', (tester) async {
    await tester.runAsync(() => heldBy('backup restore'));
    await pumpWidgetInApp(tester, const SizedBox());
    ReleaseRestoreDialog.maybePrompt();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ReleaseRestoreDialog), findsOneWidget);
    await tester.tap(find.byKey(const Key('cloud.releaseLater')));
    await tester.pump(const Duration(milliseconds: 400));
    ReleaseRestoreDialog.maybePrompt();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ReleaseRestoreDialog), findsNothing);
  });

  for (final dark in [false, true]) {
    testWidgets('fits the smallest window, ${dark ? 'dark' : 'light'}', (tester) async {
      await tester.runAsync(() => heldBy('factory reset'));
      await pumpWidgetInApp(tester, const SizedBox(), dark: dark, size: const Size(800, 600));
      ReleaseRestoreDialog.show();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
