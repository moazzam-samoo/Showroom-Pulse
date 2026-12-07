import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('13 Reports shows range selector, bar chart/table toggle, summaries, Tax breakdown, and PDF preview',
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

    await tester.tap(find.text('Reports'));
    await tester.pump();

    // Default: This Month
    expect(find.text('Reports'), findsWidgets);
    expect(find.text('Saddar · 01–10 Dec 2026'), findsOneWidget);
    expect(find.text('This Month'), findsOneWidget);
    expect(find.text('Sales & Profit'), findsOneWidget);
    expect(find.text('Rs 4,75,000'), findsOneWidget);
    expect(find.text('Rs 53,000'), findsOneWidget);

    expect(find.text('Outstanding EMIs'), findsOneWidget);
    expect(find.text('5 active contracts'), findsOneWidget);
    expect(find.text('Rs 4,40,000'), findsOneWidget);

    expect(find.text('Stock Valuation'), findsOneWidget);
    expect(find.text('5 bikes at cost'), findsOneWidget);
    expect(find.text('Rs 11,00,000'), findsOneWidget);

    expect(find.text('Tax Collected'), findsOneWidget);
    expect(find.text('Liability separate from profit'), findsOneWidget);
    expect(find.text('Rs 55,800'), findsOneWidget);

    // Chart -> Table toggle
    await tester.tap(find.text('Table'));
    await tester.pump();
    expect(find.text('Period'), findsOneWidget);
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Chart'), findsOneWidget);

    await tester.tap(find.text('Chart'));
    await tester.pumpAndSettle();
    expect(find.text('Table'), findsOneWidget);

    // Tap W1 bar -> dynamically updates Sales & Profit card to W1 (01-07 Dec)
    await tester.tap(find.byKey(const Key('report_bar_0')));
    await tester.pumpAndSettle();
    expect(find.text('W1 · 01–07 Dec'), findsOneWidget);
    expect(find.text('Total sales (1 bike)'), findsOneWidget);
    expect(find.text('Rs 1,65,000'), findsOneWidget);
    expect(find.text('Rs 13,000'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);

    // Tap Now bar -> dynamically updates to 10 Dec
    await tester.tap(find.byKey(const Key('report_bar_3')));
    await tester.pumpAndSettle();
    expect(find.text('Now · 10 Dec'), findsOneWidget);
    expect(find.text('Total sales (2 bikes)'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.text('Rs 40,000'), findsOneWidget);

    // Tap All reset button -> restores full This Month totals
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Rs 4,75,000'), findsOneWidget);
    expect(find.text('Rs 53,000'), findsOneWidget);

    // Select W1 then switch range to Today -> clears selected bar
    await tester.tap(find.byKey(const Key('report_bar_0')));
    await tester.pumpAndSettle();
    expect(find.text('W1 · 01–07 Dec'), findsOneWidget);

    // Change range to Today
    await tester.tap(find.text('This Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today').last);
    await tester.pumpAndSettle();
    expect(find.text('Saddar · 10 Dec 2026'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.text('W1 · 01–07 Dec'), findsNothing);

    // Change range to All Time -> Tax Collected updates to Rs 1,49,400
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All Time'));
    await tester.pumpAndSettle();
    expect(find.text('Rs 1,49,400'), findsOneWidget);

    // Select Tax Collected row -> shows separate net tax liability
    final taxRow = find.text('Tax Collected');
    await tester.ensureVisible(taxRow);
    await tester.tap(taxRow);
    await tester.pump();
    expect(find.text('Net tax liability'), findsOneWidget);
    expect(find.text('Rs 1,09,400'), findsOneWidget);

    // Download PDF opens PDF Preview
    final pdfBtn = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(pdfBtn, 150);
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();
    expect(find.text('PDF Preview'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Blocking offline no-cache hides amounts
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('Offline · No saved snapshot'), findsOneWidget);
    expect(find.text('Rs 4,40,000'), findsNothing);
  });

  testWidgets('13 Reports handles 360dp width and 1.4x text scale without overflow',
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
    await tester.tap(find.text('Reports'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
