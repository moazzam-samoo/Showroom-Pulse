import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_logo.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('01 Splash renders logo, title, status, and routes firstLaunch to Welcome',
      (tester) async {
    final controller = MockAppController()
      ..setStartupScenario(StartupScenario.firstLaunch);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.splash,
        splashDelay: const Duration(milliseconds: 200),
      ),
    );
    await tester.pump();

    expect(find.byType(SpLogo), findsOneWidget);
    expect(find.text('Showroom Pulse'), findsOneWidget);
    expect(find.text('Checking showroom access...'), findsOneWidget);
    expect(find.byTooltip('Preview Scenarios'), findsNothing);

    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Enter Pairing Code'), findsOneWidget);
    expect(find.byTooltip('Preview Scenarios'), findsNothing);
    final rootNavigator = Navigator.of(tester.element(find.text('Sign In')));
    expect(rootNavigator.canPop(), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('01 Splash routes returningLocked to App Lock and locks owner session',
      (tester) async {
    final controller = MockAppController()
      ..setStartupScenario(StartupScenario.returningLocked);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.splash,
        splashDelay: const Duration(milliseconds: 150),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(controller.isOwner, isTrue);
    expect(controller.isLocked, isTrue);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);
  });

  testWidgets('01 Splash routes pendingDevice to Device Access', (tester) async {
    final controller = MockAppController()
      ..setStartupScenario(StartupScenario.pendingDevice);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.splash,
        splashDelay: const Duration(milliseconds: 150),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(controller.pairingStatus, PairingStatus.waiting);
    expect(find.textContaining('Device Access'), findsWidgets);
  });

  testWidgets('01 Splash startupError shows Retry and recovers when retried',
      (tester) async {
    final controller = MockAppController()
      ..setStartupScenario(StartupScenario.startupError);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.splash,
        splashDelay: const Duration(milliseconds: 150),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();

    expect(find.text('Startup check failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    controller.setStartupScenario(StartupScenario.firstLaunch);
    await tester.tap(find.text('Retry'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('01 Splash handles compact 360dp width, large text, and reduced motion',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..setStartupScenario(StartupScenario.firstLaunch);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.splash,
          splashDelay: const Duration(milliseconds: 150),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
