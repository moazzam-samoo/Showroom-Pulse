import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/customers/customer_profile_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/contract_detail_screen.dart';
import 'package:showroom_pulse_mobile/features/stock/bike_detail_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '28 Contract Detail shows verified balance, full 6-EMI schedule, links, payment history, PDF, and zero Collect Payment',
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

    await tester.tap(find.text('Due EMIs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali Demo').first);
    await tester.pumpAndSettle();

    expect(find.byType(ContractDetailScreen), findsOneWidget);
    expect(find.text('Contract #SP-409'), findsOneWidget);
    expect(find.text('Verified Remaining Balance'), findsOneWidget);
    expect(find.text('Rs 90,000'), findsOneWidget);
    expect(find.textContaining('Rs 1,28,000'), findsWidgets);
    expect(find.text('Down + upfront tax paid'), findsOneWidget);
    expect(find.text('Rs 38,000'), findsWidgets);

    // Excludes R3 Collect Payment button & sheet
    expect(find.textContaining('Collect Payment'), findsNothing);

    final listScrollable = find.descendant(
      of: find.byType(ContractDetailScreen),
      matching: find.byType(Scrollable),
    );

    final scheduleHeader = find.text('Schedule (6 EMIs)');
    await tester.scrollUntilVisible(
      scheduleHeader,
      140,
      scrollable: listScrollable,
    );
    expect(scheduleHeader, findsOneWidget);

    // Full 6-EMI schedule is rendered
    for (var i = 1; i <= 6; i++) {
      final emiFinder = find.textContaining('EMI $i ·');
      await tester.scrollUntilVisible(
        emiFinder,
        140,
        scrollable: listScrollable,
      );
      expect(emiFinder, findsOneWidget);
    }

    final paymentHistory = find.text('Payment History');
    await tester.scrollUntilVisible(
      paymentHistory,
      140,
      scrollable: listScrollable,
    );
    expect(paymentHistory, findsOneWidget);

    // Scroll back to top so customer and bike links are visible
    await tester.scrollUntilVisible(
      find.text('Verified Remaining Balance'),
      -200,
      scrollable: listScrollable,
    );

    // Customer link -> 31 Customer Profile
    await tester.tap(find.text('Ali Demo'));
    await tester.pumpAndSettle();
    expect(find.byType(CustomerProfileScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);

    // Bike link -> 20 Bike Detail
    await tester.tap(find.textContaining('Honda CG125').last);
    await tester.pumpAndSettle();
    expect(find.byType(BikeDetailScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(ContractDetailScreen), findsOneWidget);

    // Download PDF opens PDF Preview
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.text('PDF Preview'), findsWidgets);
  });

  testWidgets(
      '28 Contract Detail handles 360dp width and 1.4x text scale without overflow',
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
    final dueEmis = find.text('Due EMIs');
    await tester.ensureVisible(dueEmis);
    await tester.tap(dueEmis);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ali Demo').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
