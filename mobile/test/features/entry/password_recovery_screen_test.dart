import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('06 Password Recovery validates email, shows owner guidance, and handles preview reset',
      (tester) async {
    final controller = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.signIn,
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();

    expect(find.text('Reset your password'), findsOneWidget);
    expect(find.textContaining('Settings → Cloud'), findsOneWidget);
    expect(find.textContaining('Staff & Roles'), findsNothing);

    // Invalid email
    await tester.tap(find.text('Try Password Reset'));
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);

    // Offline state prevents confirmation
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.enterText(
      find.byType(TextField),
      SampleFixtures.ownerEmail,
    );
    await tester.tap(find.text('Try Password Reset'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      find.text('Connection unavailable. Check your internet and try again.'),
      findsOneWidget,
    );
    expect(find.text('Password reset example'), findsNothing);

    // Connected submit shows generic preview confirmation & mock resend
    controller.setSyncScenario(SyncScenario.synced);
    await tester.tap(find.text('Try Password Reset'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();

    expect(find.text('Password reset example'), findsOneWidget);
    expect(find.textContaining('This example ends here.'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(find.textContaining('Tried again 1 time'), findsOneWidget);

    await tester.tap(find.text('Return to Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Use your showroom email and password'), findsOneWidget);
  });

  testWidgets('06 Password Recovery fits 360dp with large text and open keyboard',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          viewInsets: EdgeInsets.only(bottom: 240),
        ),
        child: ShowroomPulseApp(
          controller: MockAppController(),
          initialRoute: SpRoutes.recovery,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
