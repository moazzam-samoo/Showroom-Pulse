import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('04 Demo Mode sheet opens from Welcome, starts isolated demo, and exits cleanly',
      (tester) async {
    final controller = MockAppController();
    controller.currentWorkspace.stockQuery = 'OwnerFilterKeep';

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.welcome,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('View Demo'));
    await tester.pumpAndSettle();

    expect(find.text('Demo · Nothing is saved'), findsOneWidget);
    expect(find.text('Showroom Pulse Demo · Saddar'), findsOneWidget);
    expect(
      find.text('Includes sample Honda CG125 & CD70 records'),
      findsOneWidget,
    );
    expect(
      find.text('Read-only preview · Exit Demo clears session'),
      findsOneWidget,
    );
    expect(find.text('Start Demo'), findsOneWidget);
    expect(find.text('Back to Welcome'), findsOneWidget);

    // Back to Welcome dismisses sheet without entering Demo
    await tester.tap(find.text('Back to Welcome'));
    await tester.pumpAndSettle();
    expect(controller.sessionMode, SessionMode.signedOut);
    expect(find.text('Sign In'), findsOneWidget);

    // Open again and Start Demo
    await tester.tap(find.text('View Demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Demo'));
    await tester.pumpAndSettle();

    expect(controller.isDemo, isTrue);
    expect(controller.currentWorkspace.stockQuery, isEmpty);
    expect(find.text('Demo · Nothing is saved'), findsOneWidget);
    expect(find.text('Showroom Pulse Demo'), findsOneWidget);

    // Exit Demo clears demo session and returns to Welcome
    await tester.tap(find.text('Exit Demo'));
    await tester.pumpAndSettle();

    expect(controller.sessionMode, SessionMode.signedOut);
    expect(find.text('Sign In'), findsOneWidget);

    // Owner session remained untouched
    controller.startOwnerSession();
    expect(controller.currentWorkspace.stockQuery, 'OwnerFilterKeep');
  });

  testWidgets('04 Demo Mode sheet fits 360x800 at 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
        ),
        child: ShowroomPulseApp(
          controller: MockAppController(),
          initialRoute: SpRoutes.welcome,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('View Demo'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Sign In'), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
