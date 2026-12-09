import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/customers/customer_profile_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/stock/bike_detail_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '31 Customer Profile shows masked details, simulated Call, Contracts & Bikes links, CNIC PC guidance, and PDF preview',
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

    await tester.tap(find.text('Ali Demo'));
    await tester.pumpAndSettle();

    expect(find.byType(CustomerProfileScreen), findsOneWidget);
    expect(find.text('Ali Demo'), findsOneWidget);
    expect(find.text('Saddar'), findsOneWidget);
    expect(find.text('0300-••••-4821'), findsOneWidget);
    expect(find.text('CNIC: 41304-•••••••-1'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    // Simulated Call button shows preview snackbar
    await tester.tap(find.widgetWithText(OutlinedButton, 'Call'));
    await tester.pump();
    expect(find.textContaining('Example call'), findsOneWidget);
    ScaffoldMessenger.of(
      tester.element(find.byType(CustomerProfileScreen)),
    ).clearSnackBars();
    await tester.pumpAndSettle();

    // Documents section has PC-only CNIC guidance
    await tester.scrollUntilVisible(find.text('CNIC & Sale Agreement'), 120);
    expect(find.text('Documents'), findsOneWidget);
    expect(find.text('CNIC & Sale Agreement'), findsOneWidget);
    expect(find.textContaining('showroom computer'), findsOneWidget);

    // Contract link -> 28 Contract Detail
    await tester.ensureVisible(find.textContaining('Contract #SP-409'));
    await tester.tap(find.textContaining('Contract #SP-409'));
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProfileScreen), findsOneWidget);

    // Linked bike -> 20 Bike Detail
    await tester.ensureVisible(find.text('Honda CG125 · 2026').first);
    await tester.tap(find.text('Honda CG125 · 2026').first);
    await tester.pumpAndSettle();
    expect(find.byType(BikeDetailScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProfileScreen), findsOneWidget);

    // Download PDF opens PDF Preview
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.text('PDF Preview'), findsWidgets);
  });

  testWidgets(
      '31 Customer Profile handles 360dp width and 1.4x text scale without overflow',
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
    await tester.tap(find.text('Ali Demo'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
