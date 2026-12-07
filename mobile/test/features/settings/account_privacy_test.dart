import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('16 Account & Privacy renders public-only policy from Welcome',
      (tester) async {
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: MockAppController(),
        initialRoute: SpRoutes.privacyPublic,
      ),
    );
    await tester.pump();

    expect(find.text('Account & Privacy'), findsOneWidget);
    expect(find.text('Public Privacy Policy · R1'), findsOneWidget);
    expect(find.text('Clear cached documents'), findsNothing);
    expect(find.text('Request account deletion'), findsNothing);
    expect(find.textContaining('Windows PC'), findsWidgets);
  });

  testWidgets('16 Account & Privacy clears cache, handles deletion failure & retry, and preserves ledger',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..startOwnerSession()
      ..setSimulateDeletionFailure(true);
    final initialSalesCount = controller.currentWorkspace.sales.length;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump();
    final privacyRow = find.text('Account & Privacy');
    await tester.scrollUntilVisible(
      privacyRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(privacyRow);
    await tester.pumpAndSettle();

    expect(find.text('Local Cache & Policy'), findsOneWidget);
    expect(find.text('Cached documents'), findsOneWidget);
    expect(find.text('12.4 MB'), findsOneWidget);

    // Clear cached documents with confirmation
    await tester.tap(find.text('Clear cached documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Clear Cache'));
    await tester.pumpAndSettle();

    expect(controller.currentWorkspace.cachedDocsMb, 0);
    expect(find.text('0.0 MB'), findsOneWidget);
    expect(controller.currentWorkspace.sales.length, initialSalesCount);

    // Let cache-cleared SnackBar dismiss before continuing
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Simulated deletion failure -> retry -> submitted
    await tester.tap(find.text('Request account deletion'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm Request'));
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump();

    expect(find.textContaining('simulated failure'), findsOneWidget);
    expect(find.text('Retry Request'), findsOneWidget);

    controller.setSimulateDeletionFailure(false);
    await tester.tap(find.text('Retry Request'));
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump();

    expect(
      find.textContaining('Preview: deletion request recorded'),
      findsOneWidget,
    );
    expect(controller.currentWorkspace.sales.length, initialSalesCount);
  });

  testWidgets('16 Account & Privacy handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: MockAppController(),
          initialRoute: SpRoutes.privacyPublic,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
