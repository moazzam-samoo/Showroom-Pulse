import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/models/subscription_info.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('12 Alerts renders date groups, unread counts, toggles, Mark all read, and Contract link',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();

    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Saddar · 3 unread'), findsOneWidget);
    expect(find.text('Today · 10 Dec 2026'), findsOneWidget);
    expect(find.text('Earlier'), findsOneWidget);
    expect(find.text('Due EMI · Ali Demo'), findsOneWidget);
    expect(find.text('Overdue EMI · Sara Demo'), findsOneWidget);
    expect(find.text('Showroom backup completed'), findsOneWidget);
    expect(find.text('Rs 15,000'), findsNWidgets(2));

    // Toggle unread on Sara alert -> marks read (2 unread) then unread again (3 unread)
    await tester.tap(find.byTooltip('Mark read').at(1));
    await tester.pump();
    expect(find.text('Saddar · 2 unread'), findsOneWidget);

    await tester.tap(find.byTooltip('Mark unread').first);
    await tester.pump();
    expect(find.text('Saddar · 3 unread'), findsOneWidget);

    // Tap Due EMI · Ali Demo -> marks it read & opens Contract Detail (#SP-409), Back restores Alerts
    await tester.tap(find.text('Due EMI · Ali Demo'));
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);
    expect(find.text('Contract #SP-409'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Saddar · 2 unread'), findsOneWidget);

    // Mark all read clears remaining unread count
    await tester.tap(find.text('Mark all read'));
    await tester.pump();
    expect(controller.currentWorkspace.unreadAlertCount, 0);
    expect(find.text('Saddar · 0 unread'), findsOneWidget);

    // Simulated empty state
    controller.setSimulateEmptyAlerts(true);
    await tester.pump();
    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgets('12 open Alerts hides deleted or missing snapshots',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();

    final alert = find.text('Due EMI · Ali Demo');
    controller.setSyncScenario(SyncScenario.offlineCached);
    await tester.pump();
    expect(alert, findsOneWidget);

    controller.setSyncScenario(SyncScenario.onlineCopyDeleted);
    await tester.pump();
    expect(find.text('Online copy deleted'), findsOneWidget);
    expect(alert, findsNothing);
    expect(find.text('Saddar · 3 unread'), findsNothing);
    expect(find.text('Mark all read'), findsNothing);

    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(alert, findsNothing);

    controller.setSyncScenario(SyncScenario.synced);
    controller.setCloudPlanKind(CloudPlanKind.deleted);
    await tester.pump();
    expect(find.text('Online copy deleted'), findsOneWidget);
    expect(alert, findsNothing);

    controller.setCloudPlanKind(CloudPlanKind.active);
    await tester.pump();
    expect(alert, findsOneWidget);
  });

  testWidgets(
      '12 Alerts handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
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
    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
