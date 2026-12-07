import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('03 Pairing validates phone name and all code error states',
      (tester) async {
    final controller = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.pairing),
    );
    await tester.pump();

    expect(find.text('Type code'), findsOneWidget);
    expect(find.text('Try QR Code'), findsOneWidget);
    expect(
      find.textContaining('Windows: Settings → Cloud → Pair a phone'),
      findsOneWidget,
    );
    expect(find.text('Phone name'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
      SampleFixtures.defaultPhoneName,
    );

    // Empty phone name inline error
    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump();
    expect(find.text('Enter a name for this phone.'), findsOneWidget);

    // Restore phone name
    await tester.enterText(find.byType(TextField).at(0), 'Saddar Owner Pixel');

    // Expired
    await tester.enterText(find.byType(TextField).at(1), '111222');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.textContaining('expired'), findsOneWidget);

    // Already used
    await tester.enterText(find.byType(TextField).at(1), '222333');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.textContaining('already used'), findsOneWidget);

    // Phone limit reached
    await tester.enterText(find.byType(TextField).at(1), '333444');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      find.text('All phones on your plan are in use. Remove one on the PC.'),
      findsOneWidget,
    );

    // Offline
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.enterText(find.byType(TextField).at(1), '482910');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.textContaining('No internet connection'), findsOneWidget);

    // Valid 482910 routes to 09 Device Access and marks code single-use
    controller.setSyncScenario(SyncScenario.synced);
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(controller.pendingPhoneName, 'Saddar Owner Pixel');
    expect(controller.pairingStatus, PairingStatus.waiting);
    expect(find.textContaining('Device Access'), findsWidgets);
    expect(controller.submitPairingCode('482910', phoneName: 'Test'), isNotNull);
  });

  testWidgets('03 Pairing Scan QR tab simulates scan payload and Sign in instead routes to 05',
      (tester) async {
    final controller = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.pairing),
    );
    await tester.pump();

    await tester.tap(find.text('Try QR Code'));
    await tester.pump();
    expect(find.text('Example QR Code'), findsOneWidget);
    expect(find.text(SampleFixtures.sampleQrPayload), findsNothing);

    await tester.tap(find.text('Use Sample Code'));
    await tester.pump();
    expect(
      tester.widget<TextField>(find.byType(TextField).at(1)).controller?.text,
      '482910',
    );
    expect(find.textContaining('QR code read'), findsOneWidget);

    await tester.tap(find.text('Sign in instead'));
    await tester.pumpAndSettle();
    expect(find.text('Use your showroom email and password'), findsOneWidget);
  });

  testWidgets('03 Pairing handles 444555 denial flow and 360dp large text',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          viewInsets: EdgeInsets.only(bottom: 240),
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.pairing,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.enterText(find.byType(TextField).at(1), '444555');
    await tester.tap(find.text('Verify Pairing Code'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(controller.pairingStatus, PairingStatus.waiting);
    controller.checkPairingStatus();
    expect(controller.pairingStatus, PairingStatus.denied);
  });
}
// Authored by: Moazzam Samoo
