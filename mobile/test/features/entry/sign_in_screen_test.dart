import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_logo.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('05 Sign In validates inputs, toggles password, and handles errors',
      (tester) async {
    final controller = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.signIn,
      ),
    );
    await tester.pump();

    expect(find.byType(SpLogo), findsOneWidget);
    final logoWidget = tester.widget<SpLogo>(find.byType(SpLogo));
    expect(logoWidget.size, greaterThanOrEqualTo(80));
    final logoCenterX = tester.getCenter(find.byType(SpLogo)).dx;
    final screenCenterX =
        tester.getRect(find.byType(Scaffold)).center.dx;
    expect((logoCenterX - screenCenterX).abs(), lessThan(2.0));
    expect(find.text('Sign in to Showroom Pulse'), findsOneWidget);
    expect(find.text('Use your showroom email and password'), findsOneWidget);
    expect(find.textContaining('staff'), findsNothing);
    expect(find.text('Forgot password?'), findsOneWidget);

    final signInBtn = find.widgetWithText(ElevatedButton, 'Sign In');
    expect(tester.getSize(signInBtn).height, greaterThanOrEqualTo(48));

    // Empty validation
    await tester.tap(signInBtn);
    await tester.pump();
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);

    // Short password validation
    await tester.enterText(
      find.byType(TextField).at(0),
      SampleFixtures.ownerEmail,
    );
    await tester.enterText(find.byType(TextField).at(1), '12345');
    await tester.tap(signInBtn);
    await tester.pump();
    expect(find.text('Password must be at least 8 characters.'), findsOneWidget);

    // Toggle password visibility
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);

    // Wrong credentials retains typed email
    await tester.enterText(find.byType(TextField).at(1), 'WrongPass123!');
    await tester.tap(signInBtn);
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(find.text('Incorrect email or password. Try again.'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
      SampleFixtures.ownerEmail,
    );

    // Offline credentials error
    await tester.enterText(
      find.byType(TextField).at(0),
      SampleFixtures.offlineEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      SampleFixtures.ownerPassword,
    );
    await tester.tap(signInBtn);
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pump();
    expect(
      find.text('Connection unavailable. Check your internet and try again.'),
      findsOneWidget,
    );
  });

  testWidgets('05 Sign In routes owner, unassigned, pending, and recovery paths',
      (tester) async {
    // 1) Normal owner skips 08 -> 10 setup
    final ownerCtrl = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: ownerCtrl, initialRoute: SpRoutes.signIn),
    );
    await tester.pump();

    await tester.enterText(
      find.byType(TextField).at(0),
      SampleFixtures.ownerEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      SampleFixtures.ownerPassword,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(ownerCtrl.isOwner, isTrue);
    expect(find.textContaining('App Lock'), findsWidgets);

    // 2) Unassigned routes to 08 Choose Showroom
    final unassignedCtrl = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: unassignedCtrl,
        initialRoute: SpRoutes.signIn,
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byType(TextField).at(0),
      SampleFixtures.unassignedEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      SampleFixtures.ownerPassword,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(
      unassignedCtrl.workspaceScenario,
      WorkspaceAccessScenario.unassigned,
    );
    expect(find.textContaining('Choose Showroom'), findsWidgets);

    // 3) Pending device routes to 09 Device Access
    final pendingCtrl = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: pendingCtrl,
        initialRoute: SpRoutes.signIn,
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.byType(TextField).at(0),
      SampleFixtures.pendingEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      SampleFixtures.ownerPassword,
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.pumpAndSettle();

    expect(pendingCtrl.pairingStatus, PairingStatus.waiting);
    expect(find.textContaining('Device Access'), findsWidgets);

    // 4) Forgot password opens 06 Password Recovery
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: MockAppController(),
        initialRoute: SpRoutes.signIn,
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Forgot password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset your password'), findsOneWidget);
  });

  testWidgets('05 Sign In handles 360dp, large text, and open keyboard without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          viewInsets: EdgeInsets.only(bottom: 260),
        ),
        child: ShowroomPulseApp(
          controller: MockAppController(),
          initialRoute: SpRoutes.signIn,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
