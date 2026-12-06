import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_logo.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('02 Welcome renders brand, actions, and navigates to entry routes',
      (tester) async {
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: MockAppController(),
        initialRoute: SpRoutes.welcome,
      ),
    );
    await tester.pump();

    expect(find.byType(SpLogo), findsOneWidget);
    expect(find.text('Showroom Pulse'), findsOneWidget);
    expect(
      find.text(
        'Check showroom sales, stock, and installment collections on Android with Cloud sync from your branch PC.',
      ),
      findsOneWidget,
    );
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Enter Pairing Code'), findsOneWidget);
    expect(find.text('View Demo'), findsOneWidget);

    expect(
      tester.getSize(find.widgetWithText(ElevatedButton, 'Sign In')).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester
          .getSize(find.widgetWithText(OutlinedButton, 'Enter Pairing Code'))
          .height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sign In'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Enter Pairing Code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter Pairing Code'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Account & Privacy'), findsWidgets);
  });

  testWidgets('02 Welcome adapts across 360/390/430 widths and 1.5x text without overflow',
      (tester) async {
    for (final width in [360.0, 390.0, 430.0]) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, 844);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: Size(width, 844),
            textScaler: const TextScaler.linear(1.5),
          ),
          child: ShowroomPulseApp(
            controller: MockAppController(),
            initialRoute: SpRoutes.welcome,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.reset);
  });
}
// Authored by: Moazzam Samoo
