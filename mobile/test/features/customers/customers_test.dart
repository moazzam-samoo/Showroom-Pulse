import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/customers/customer_profile_screen.dart';
import 'package:showroom_pulse_mobile/features/customers/customers_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '30 Customers displays masked identifiers, initials avatars, search, empty reset, preserves query across Profile, and handles offlineNoCache',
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
    final customersRow = find.text('Customers');
    await tester.scrollUntilVisible(
      customersRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(customersRow);
    await tester.pumpAndSettle();

    expect(find.byType(CustomersScreen), findsOneWidget);
    expect(find.text('Saddar · Read-only R1'), findsOneWidget);
    expect(find.text('Ali Demo'), findsOneWidget);
    expect(find.text('Sara Demo'), findsOneWidget);
    expect(find.textContaining('0300-••••-4821'), findsOneWidget);
    expect(find.textContaining('41304-•••••••-1'), findsOneWidget);
    expect(find.text('AD'), findsOneWidget);
    expect(find.text('SD'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    // Search filters down to Sara Demo
    await tester.enterText(find.byType(TextField), 'Sara');
    await tester.pump();
    expect(find.text('Sara Demo'), findsOneWidget);
    expect(find.text('Ali Demo'), findsNothing);

    // No match shows empty state and Clear Search resets list
    await tester.enterText(find.byType(TextField), 'ZZZZ-NO-MATCH');
    await tester.pump();
    expect(find.text('No matching customers'), findsOneWidget);
    await tester.tap(find.text('Clear Search'));
    await tester.pump();
    expect(find.text('Ali Demo'), findsOneWidget);

    // Search 'Ali', tap Ali Demo -> 31 Customer Profile, Back preserves search query
    await tester.enterText(find.byType(TextField), 'Ali');
    await tester.pump();
    await tester.tap(find.text('Ali Demo'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProfileScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomersScreen), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      'Ali',
    );

    // Offline with no cache hides customer records
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('Ali Demo'), findsNothing);
    expect(find.text('Offline · No saved snapshot'), findsOneWidget);
  });

  testWidgets(
      '30 Customers handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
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
    final customersRow = find.text('Customers');
    await tester.scrollUntilVisible(
      customersRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(customersRow);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
