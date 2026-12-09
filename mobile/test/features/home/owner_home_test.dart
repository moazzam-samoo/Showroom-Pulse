import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/core/theme/sp_colors.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_sync_subtitle.dart';
import 'package:showroom_pulse_mobile/data/models/subscription_info.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../../data/record_samples.dart';

void main() {
  testWidgets('11 Retry restores the mock snapshot after a sync error',
      (tester) async {
    final controller = MockAppController()
      ..startOwnerSession()
      ..setSyncScenario(SyncScenario.errorRetry);
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell),
    );
    await tester.pumpAndSettle();

    expect(find.text('Could not update showroom data'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(controller.syncScenario, SyncScenario.synced);
    expect(find.text('Could not update showroom data'), findsNothing);
    expect(find.text('Rs 3,10,000'), findsOneWidget);

    controller.setSyncScenario(SyncScenario.errorRetry);
    await tester.pump();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(find.text('Updating Sample Motors...'), findsOneWidget);

    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pumpAndSettle();
    expect(controller.syncScenario, SyncScenario.offlineNoCache);
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsNothing);
  });

  testWidgets(
      '11 Owner Home displays reconciled KPIs, shortcuts, activity, and navigation',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    expect(find.text('Sample Motors'), findsOneWidget);
    expect(find.textContaining('Saddar'), findsWidgets);
    expect(find.textContaining('Updated · 10 Dec, 4:12 pm'), findsOneWidget);
    final syncIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byIcon(Icons.cloud_done_outlined),
      ),
    );
    expect(syncIcon.color, SpColors.successText);
    final syncText = tester.widget<Text>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byType(Text),
      ),
    );
    final hasGreenUpdatedSpan = (syncText.textSpan as TextSpan?)?.children?.any(
          (span) =>
              span is TextSpan &&
              (span.text?.contains('Updated') ?? false) &&
              span.style?.color == SpColors.successText,
        ) ??
        false;
    expect(hasGreenUpdatedSpan, isTrue);
    expect(find.byTooltip('Alerts'), findsOneWidget);

    // The four default cards on Home.
    expect(find.text('Monthly Sales'), findsOneWidget);
    expect(find.text('Rs 7,15,000'), findsOneWidget);
    expect(find.text('4 bikes in Dec 2026'), findsOneWidget);
    expect(find.text("Today's Sales"), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.text('2 bikes today'), findsOneWidget);
    expect(find.text('Available Cash'), findsOneWidget);
    expect(find.text('Rs 15,73,000'), findsOneWidget);
    expect(find.text('Rs 29L capital · Rs 23.8L allocated'), findsOneWidget);
    expect(find.text('Units in Stock'), findsOneWidget);
    expect(find.text('5 units'), findsOneWidget);
    expect(find.text('Rs 11,00,000 cost'), findsOneWidget);
    expect(find.text('Installment Value'), findsNothing);
    expect(find.text('Due EMIs'), findsOneWidget);
    expect(find.text('3 due'), findsOneWidget);
    expect(find.text('Rs 50,000'), findsOneWidget);

    // Showroom shortcuts
    expect(find.text('Showroom'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('Installments'), findsOneWidget);
    expect(find.text('5'), findsNWidgets(2));

    // Recent activity & navigation
    expect(find.text('Recent Activity'), findsOneWidget);

    // Tap Today's Sales -> Reports tab
    await tester.tap(find.text("Today's Sales"));
    await tester.pump();
    expect(controller.currentWorkspace.activeTabIndex, 1);

    // Switch back to Home and tap Bell -> 12 Alerts
    controller.setTabIndex(0);
    await tester.pump();
    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Saddar · 3 unread'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Sample Motors'), findsOneWidget);

    // Scroll to installment activity row and tap -> Contract Detail preview
    final aliActivity = find.textContaining('Ali Demo');
    await tester.scrollUntilVisible(aliActivity, 150);
    expect(aliActivity, findsWidgets);
    await tester.tap(aliActivity.first);
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);
  });

  testWidgets('11 Owner Home handles stale, offline cached, cloud off, deleted, loading, and plan banners',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    // Stale > 1 day keeps KPIs readable
    controller.setSyncScenario(SyncScenario.staleOverOneDay);
    await tester.pump();
    expect(
      find.textContaining('The PC has not sent updates since'),
      findsOneWidget,
    );
    expect(find.text('Rs 3,10,000'), findsOneWidget);

    // Cloud turned off keeps KPIs readable
    controller.setSyncScenario(SyncScenario.cloudTurnedOff);
    await tester.pump();
    expect(
      find.textContaining('Cloud is off on your computer'),
      findsOneWidget,
    );
    expect(find.text('Rs 15,73,000'), findsOneWidget);

    // Offline. Showing saved keeps KPIs readable and renders Orange Offline state
    controller.setSyncScenario(SyncScenario.offlineCached);
    await tester.pump();
    expect(find.textContaining('Offline. Showing'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.textContaining('Offline · 10 Dec, 4:12 pm'), findsOneWidget);
    final offlineIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byIcon(Icons.cloud_off_rounded),
      ),
    );
    expect(offlineIcon.color, SpColors.warningText);
    final offlineText = tester.widget<Text>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byType(Text),
      ),
    );
    final hasOrangeOfflineSpan = (offlineText.textSpan as TextSpan?)
            ?.children
            ?.any(
              (span) =>
                  span is TextSpan &&
                  (span.text?.contains('Offline') ?? false) &&
                  span.style?.color == SpColors.warningText,
            ) ??
        false;
    expect(hasOrangeOfflineSpan, isTrue);

    // Subscription grace shows safe PC renewal guidance
    controller.setSyncScenario(SyncScenario.synced);
    controller.setCloudPlanKind(CloudPlanKind.grace);
    await tester.pump();
    expect(
      find.textContaining('Cloud plan is managed on your Windows PC: Settings → Cloud'),
      findsOneWidget,
    );
    controller.setCloudPlanKind(CloudPlanKind.active);

    // Online copy deleted hides business KPIs and shows Red Needs attention
    controller.setSyncScenario(SyncScenario.onlineCopyDeleted);
    await tester.pump();
    expect(find.text('Online copy deleted'), findsWidgets);
    expect(find.textContaining('Needs attention'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsNothing);

    // Sync error retry shows Red Needs attention
    controller.setSyncScenario(SyncScenario.errorRetry);
    await tester.pump();
    expect(find.textContaining('Needs attention · Update failed'), findsOneWidget);
    final errorIcon = tester.widget<Icon>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byIcon(Icons.error_outline_rounded),
      ),
    );
    expect(errorIcon.color, SpColors.errorText);
    final errorText = tester.widget<Text>(
      find.descendant(
        of: find.byType(SpSyncSubtitle),
        matching: find.byType(Text),
      ),
    );
    final hasRedAttentionSpan = (errorText.textSpan as TextSpan?)
            ?.children
            ?.any(
              (span) =>
                  span is TextSpan &&
                  (span.text?.contains('Needs attention') ?? false) &&
                  span.style?.color == SpColors.errorText,
            ) ??
        false;
    expect(hasRedAttentionSpan, isTrue);

    // Offline no-cache & retry
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('Offline: No saved data'), findsWidgets);
    expect(find.text('Rs 3,10,000'), findsNothing);
    expect(find.text('Retry'), findsOneWidget);

    // Loading state
    controller.setSyncScenario(SyncScenario.loading);
    await tester.pump();
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsNothing);
  });

  testWidgets('11 Owner Home adapts cleanly to 360dp width and 1.4x text scale',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..startOwnerSession()
      ..setSyncScenario(SyncScenario.staleOverOneDay);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.shell,
        ),
      ),
    );
    await tester.pump();
    expect(find.textContaining('Offline · 10 Dec, 4:12 pm'), findsWidgets);
    expect(tester.takeException(), isNull);

    controller.setSyncScenario(SyncScenario.synced);
    await tester.pump();
    expect(find.textContaining('10 Dec, 4:12 pm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      '11 Recent Activity shows all showroom transactions without duplicating linked expenses and View all shows complete history',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final records = [
      RecordSamples.settings(),
      RecordSamples.bike('bike-1', maker: 'Honda', variant: 'CG125'),
      RecordSamples.customer('customer-1', name: 'Ali Raza Khan'),
      RecordSamples.sale('sale-1', date: '2026-12-10T15:00:00.000', received: 29000000),
      RecordSamples.rec('expense', 'exp-1', {
        'category': 'Utilities',
        'description': 'Electricity Bill',
        'amountPaisa': 1200000,
        'date': '2026-12-10T14:00:00.000',
      }),
      RecordSamples.rec('investment', 'inv-exp-1', {
        'type': 'withdrawal',
        'category': 'expense',
        'amountPaisa': 1200000,
        'profitAmountPaisa': 0,
        'date': '2026-12-10T14:00:00.000',
        'description': 'Expense (Utilities): Electricity Bill',
        'expenseUid': 'exp-1',
      }),
      RecordSamples.rec('investment', 'inv-buy', {
        'type': 'bikePurchase',
        'category': 'personalCapital',
        'amountPaisa': 25000000,
        'profitAmountPaisa': 0,
        'date': '2026-12-09T12:00:00.000',
        'description': 'Purchased Honda CG125',
        'bikeUid': 'bike-1',
      }),
      RecordSamples.rec('investment', 'inv-cap', {
        'type': 'capitalInjection',
        'category': 'loan',
        'amountPaisa': 50000000,
        'profitAmountPaisa': 0,
        'date': '2026-12-08T10:00:00.000',
        'description': 'Working facility',
      }),
      RecordSamples.rec('investment', 'inv-wd', {
        'type': 'withdrawal',
        'category': 'maintenance',
        'amountPaisa': 500000,
        'profitAmountPaisa': 0,
        'date': '2026-12-07T09:00:00.000',
        'description': 'Showroom paint',
      }),
      RecordSamples.rec('taxRemittance', 'remit-1', {
        'date': '2026-12-06T09:00:00.000',
        'federal': false,
        'amountPaisa': 1000000,
        'reference': 'PRA-2026-12',
      }),
    ];

    final controller = MockAppController()..startOwnerSession();
    controller.currentWorkspace.updateSnapshot(RecordMapper.toDataset([
      for (final rec in records)
        if (RecordMapper.slim(rec) case final slim?)
          SyncRecord(type: rec.type, uid: rec.uid, branchId: rec.branchId, data: slim),
    ], workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: AppClock.fixture.now())));

    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell),
    );
    await tester.pump();

    await tester.scrollUntilVisible(find.text('Expense · Utilities'), 150);
    expect(find.text('Expense · Utilities'), findsOneWidget);
    expect(find.textContaining('Electricity Bill'), findsOneWidget);
    expect(find.text('-Rs 12,000'), findsOneWidget);
    // Linked withdrawal row must NOT be duplicated.
    expect(find.text('Withdrawal · Expense'), findsNothing);

    await tester.scrollUntilVisible(find.text('Stock Added · Honda CG125'), 150);
    expect(find.text('Stock Added · Honda CG125'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Capital Added · Borrowed Capital'), 150);
    expect(find.text('Capital Added · Borrowed Capital'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Withdrawal · Maintenance'), 150);
    expect(find.text('Withdrawal · Maintenance'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Tax Remitted · Provincial'), 150);
    expect(find.text('Tax Remitted · Provincial'), findsOneWidget);

    // Tapping Expense opens Expense details sheet
    await tester.ensureVisible(find.text('Expense · Utilities'));
    await tester.tap(find.text('Expense · Utilities'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(BottomSheet), matching: find.text('Expense details')),
        findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    // Tapping View all opens complete All Activity sheet
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View all'));
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    expect(find.descendant(of: sheet, matching: find.textContaining('All Activity')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Tax Remitted · Provincial'),
      150,
      scrollable: find.descendant(of: sheet, matching: find.byType(Scrollable)),
    );
    expect(find.descendant(of: sheet, matching: find.text('Tax Remitted · Provincial')),
        findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
