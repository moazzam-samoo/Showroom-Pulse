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
      find.text('See examples with Honda CG125 and CD70 bikes'),
      findsOneWidget,
    );
    expect(
      find.text('Tap Exit Demo anytime to return to the welcome screen.'),
      findsOneWidget,
    );
    expect(find.text('Start Demo'), findsOneWidget);
    expect(find.text('Back to Welcome'), findsOneWidget);

    // Back to Welcome dismisses sheet without entering Demo
    await tester.tap(find.text('Back to Welcome'));
    await tester.pumpAndSettle();
    expect(controller.sessionMode, SessionMode.signedOut);
    expect(find.text('Enter Pairing Code'), findsOneWidget);

    // Open again and Start Demo
    await tester.tap(find.text('View Demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start Demo'));
    await tester.pumpAndSettle();

    expect(controller.isDemo, isTrue);
    expect(controller.currentWorkspace.stockQuery, isEmpty);
    expect(find.text('Demo · Nothing is saved'), findsOneWidget);
    expect(find.text('Showroom Pulse Demo'), findsOneWidget);
    expect(find.textContaining('Sample data'), findsOneWidget);

    // Exit Demo clears demo session and returns to Welcome
    await tester.tap(find.text('Exit Demo'));
    await tester.pumpAndSettle();

    expect(controller.sessionMode, SessionMode.signedOut);
    expect(find.text('Enter Pairing Code'), findsOneWidget);

    // Owner session remained untouched
    controller.startOwnerSession();
    expect(controller.currentWorkspace.stockQuery, 'OwnerFilterKeep');
  });

  testWidgets('04 Demo banner and Exit Demo clear the Android status bar',
      (tester) async {
    const statusBarHeight = 32.0;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    tester.view.padding = const FakeViewPadding(top: statusBarHeight);
    tester.view.viewPadding = const FakeViewPadding(top: statusBarHeight);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startDemo();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell),
    );
    await tester.pumpAndSettle();

    final exit = find.widgetWithText(TextButton, 'Exit Demo');
    expect(tester.getTopLeft(exit).dy, greaterThanOrEqualTo(statusBarHeight));
    await tester.tap(exit);
    await tester.pumpAndSettle();
    expect(find.text('View Demo'), findsOneWidget);
  });

  testWidgets(
      '04 Demo Mode sheet fits 360x800 at 1.4x text scale without overflow',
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
    expect(find.text('Enter Pairing Code'), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
