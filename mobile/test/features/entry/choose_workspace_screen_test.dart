import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('08 Choose Workspace shows single showroom and opens App Lock Setup',
      (tester) async {
    final controller = MockAppController()
      ..setWorkspaceScenario(WorkspaceAccessScenario.assignedSingle);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    expect(find.text('Choose Workspace'), findsOneWidget);
    expect(find.text('1 showroom'), findsOneWidget);
    expect(find.text('Sample Motors'), findsOneWidget);
    expect(find.text('Saddar · Owner'), findsOneWidget);
    expect(find.text('Synced · 10 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Manager'), findsNothing);
    expect(find.text('2 showrooms'), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Sample Motors'));
    await tester.pumpAndSettle();

    expect(controller.isOwner, isTrue);
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
  });

  testWidgets('08 Choose Workspace routes to Unlock when PIN already set and supports pairing link',
      (tester) async {
    final controller = MockAppController()
      ..configurePin('2580')
      ..setWorkspaceScenario(WorkspaceAccessScenario.assignedSingle);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Not connected yet? Enter pairing code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Pairing Code'), findsOneWidget);

    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Sample Motors'));
    await tester.pumpAndSettle();

    expect(controller.isOwner, isTrue);
    expect(controller.isLocked, isTrue);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
  });

  testWidgets('08 Choose Workspace renders unassigned state with zero business amounts',
      (tester) async {
    final controller = MockAppController()
      ..setWorkspaceScenario(WorkspaceAccessScenario.unassigned);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    expect(find.text('0 showrooms'), findsOneWidget);
    expect(find.text('Not connected yet'), findsOneWidget);
    expect(find.textContaining('Settings → Cloud → Pair a phone'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Pairing Code'), findsOneWidget);

    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Sign In with Another Account'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to Showroom Pulse'), findsOneWidget);
  });

  testWidgets('08 Choose Workspace opens cached offline snapshot through App Lock',
      (tester) async {
    final controller = MockAppController()
      ..configurePin('1234')
      ..setWorkspaceScenario(WorkspaceAccessScenario.offlineCached);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    expect(find.text('Sample Motors'), findsOneWidget);
    expect(find.text('Saddar · Owner'), findsOneWidget);
    expect(find.text('Cached snapshot · 10 Dec 2026'), findsOneWidget);
    expect(find.textContaining('Offline preview'), findsOneWidget);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Cached Snapshot'));
    await tester.pumpAndSettle();

    expect(controller.syncScenario, SyncScenario.offlineCached);
    expect(controller.isOwner, isTrue);
    expect(controller.isLocked, isTrue);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
  });

  testWidgets('08 Choose Workspace handles offlineNoCache retry and revoked state',
      (tester) async {
    final controller = MockAppController()
      ..setWorkspaceScenario(WorkspaceAccessScenario.offlineNoCache);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.workspace,
      ),
    );
    await tester.pump();

    expect(find.text('Offline · No saved snapshot'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Retry Check'));
    await tester.pump();
    expect(
      find.text('Still offline. Connect to the internet and try again.'),
      findsOneWidget,
    );

    controller.setWorkspaceScenario(WorkspaceAccessScenario.assignedSingle);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Retry Check'));
    await tester.pump();
    expect(find.text('Sample Motors'), findsOneWidget);

    controller.setWorkspaceScenario(WorkspaceAccessScenario.revoked);
    await tester.pump();
    expect(find.text('No showroom access'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);

    await tester.tap(find.text('Sign In Again'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in to Showroom Pulse'), findsOneWidget);
  });

  testWidgets('08 Choose Workspace handles 360dp width, large text, and reduced motion',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..setWorkspaceScenario(WorkspaceAccessScenario.offlineCached);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.workspace,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
