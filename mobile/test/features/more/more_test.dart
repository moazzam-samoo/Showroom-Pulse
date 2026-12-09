import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      'Android Back closes details, then switches tabs, then leaves Home',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell),
    );
    await tester.pumpAndSettle();
    final rootNavigator = Navigator.of(
      tester.element(find.byTooltip('Alerts')),
      rootNavigator: true,
    );

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Security & Device'), findsOneWidget);

    expect(await rootNavigator.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(MoreScreen), findsOneWidget);

    expect(await rootNavigator.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Alerts'), findsOneWidget);
    expect(await rootNavigator.maybePop(), isFalse);

    await tester.tap(find.byTooltip('Alerts'));
    await tester.pumpAndSettle();
    expect(await rootNavigator.maybePop(), isTrue);
    await tester.pumpAndSettle();
    expect(find.byTooltip('Alerts'), findsOneWidget);
    expect(await rootNavigator.maybePop(), isFalse);
  });

  testWidgets(
      '14 More displays owner identity, all R1 links, and nested back navigation',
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

    await tester.tap(find.text('More'));
    await tester.pump();

    expect(find.text('Sample Motors · Saddar'), findsWidgets);
    expect(find.text('Owner'), findsOneWidget);
    expect(find.text(controller.currentWorkspace.ownerName), findsOneWidget);
    expect(find.text('Showroom'), findsOneWidget);
    expect(find.text('Stock'), findsOneWidget);
    expect(find.text('Installments'), findsOneWidget);
    expect(find.text('Customers'), findsOneWidget);
    expect(find.text('Investment & Capital'), findsOneWidget);
    expect(find.text('App & Privacy'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Account & Privacy'), findsOneWidget);
    expect(find.byTooltip('Preview Scenarios'), findsNothing);
    expect(find.text('Preview Scenarios (Debug)'), findsNothing);
    expect(find.text('Exit Demo'), findsNothing);

    // Navigate into Stock and pop back
    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    expect(find.text('Saddar · 14 bikes'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Owner'), findsOneWidget);

    // Navigate into Settings and pop back
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Security & Device'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Owner'), findsOneWidget);
  });

  testWidgets('14 More shows Demo identity and Exit Demo in Demo mode',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startDemo();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump();

    expect(find.text('Showroom Pulse Demo · Saddar'), findsWidgets);
    expect(find.text('Demo'), findsOneWidget);
    expect(find.text('Exit Demo'), findsWidgets);

    final exitBtn = find.widgetWithText(OutlinedButton, 'Exit Demo');
    await tester.scrollUntilVisible(
      exitBtn,
      150,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(exitBtn);
    await tester.pumpAndSettle();

    expect(controller.isDemo, isFalse);
    expect(find.text('Enter Pairing Code'), findsOneWidget);
  });

  testWidgets(
      '14 More handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startDemo();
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
    await tester.tap(find.text('More'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
