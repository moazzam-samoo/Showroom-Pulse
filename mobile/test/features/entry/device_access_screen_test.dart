import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('09 Device Access shows waiting phone, handles offline check, approves to App Lock Setup',
      (tester) async {
    final controller = MockAppController();
    await controller.submitPairingCode('482910', phoneName: 'Saddar Owner Phone');

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.deviceAccess,
      ),
    );
    await tester.pump();

    expect(find.text('Device Access'), findsOneWidget);
    expect(find.text('Waiting for the PC to Allow'), findsWidgets);
    expect(find.text('Sample Motors · Saddar'), findsOneWidget);
    expect(find.text('Switch account'), findsNothing);
    expect(find.text('Saddar Owner Phone'), findsOneWidget);
    expect(find.text('Pending approval'), findsOneWidget);

    // Offline check fails cleanly without approving
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Check status'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      find.text('No internet connection. Connect and check status again.'),
      findsOneWidget,
    );
    expect(controller.pairingStatus, PairingStatus.waiting);

    // Online check approves
    controller.setSyncScenario(SyncScenario.synced);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Check status'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();

    expect(controller.pairingStatus, PairingStatus.approved);
    expect(find.text('Phone approved'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(ElevatedButton, 'Continue to App Lock'),
    );
    await tester.pumpAndSettle();

    expect(controller.isOwner, isTrue);
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
  });

  testWidgets('09 Device Access handles denied flow from code 444555',
      (tester) async {
    final controller = MockAppController();
    await controller.submitPairingCode('444555', phoneName: 'Denied Test Phone');

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.deviceAccess,
      ),
    );
    await tester.pump();

    await tester.tap(find.widgetWithText(ElevatedButton, 'Check status'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();

    expect(controller.pairingStatus, PairingStatus.denied);
    expect(find.text('The PC denied this phone'), findsOneWidget);
    expect(find.text('Denied'), findsOneWidget);

    await tester.tap(
      find.widgetWithText(ElevatedButton, 'Enter New Pairing Code'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Enter Pairing Code'), findsOneWidget);
  });

  testWidgets('09 Device Access handles revoked state, clears owner session, and pairs again',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    controller.setPairingStatus(PairingStatus.revoked);

    expect(controller.isOwner, isFalse);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.deviceAccess,
      ),
    );
    await tester.pump();

    expect(find.text('Removed on the PC'), findsOneWidget);
    expect(find.text('Phone removed'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);

    expect(find.text('Switch account'), findsNothing);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Pair This Phone Again'));
    await tester.pumpAndSettle();
    expect(find.text('Six-digit pairing code'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('View Demo'), findsOneWidget);
  });

  testWidgets('09 Device Access handles 360dp width, large text, and reduced motion',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController();
    await controller.submitPairingCode('482910', phoneName: 'Owner Compact Phone');

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.deviceAccess,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
