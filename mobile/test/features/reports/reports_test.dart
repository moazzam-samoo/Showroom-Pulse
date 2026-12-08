import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/features/pdf/live_pdf_preview.dart';
import 'package:showroom_pulse_mobile/features/pdf/pdf_preview_screen.dart';
import 'package:showroom_pulse_mobile/features/reports/reports_calculator.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  test('Reports PDF follows the sales period and outstanding EMI selection',
      () {
    final dataset = SampleFixtures.buildOwnerWorkspace();
    const range = ReportRangeFilter.thisMonth;
    final asOf = DateTime(2026, 12, 10, 16, 12);
    final weekOne = ReportsCalculator.compute(dataset, range).buckets.first;
    final sales = ReportsCalculator.buildPdfSpec(
      ds: dataset,
      range: range,
      section: ReportSectionKind.salesAndProfit,
      asOf: asOf,
      salesBucket: weekOne,
    );
    expect(sales.periodLabel, 'This Month · 01–07 Dec 2026');
    expect(sales.summaryRows.first.label, 'Total sales (2 bikes)');
    expect(sales.summaryRows.first.value, 'Rs 4,05,000');
    expect(sales.summaryRows.last.value, 'Rs 13,000');
    expect(sales.sections.single.items.single.label, weekOne.periodLabel);

    final installments = ReportsCalculator.buildPdfSpec(
      ds: dataset,
      range: range,
      section: ReportSectionKind.outstandingEmis,
      asOf: asOf,
      salesBucket: weekOne,
    );
    expect(installments.title, 'Outstanding EMIs Report');
    expect(installments.periodLabel, contains('01–31 Dec'));
    expect(installments.summaryRows.first.value, '5');
    expect(installments.summaryRows.last.value, 'Rs 4,40,000');
    expect(installments.sections.single.items, hasLength(5));
  });

  testWidgets(
      '13 Reports shows range selector, bar chart/table toggle, summaries, Tax breakdown, and PDF preview',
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
    expect(find.text('Saddar · 01–31 Dec 2026'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'This Month'), findsOneWidget);
    expect(find.text('Sales & Profit'), findsOneWidget);
    expect(find.text('Rs 7,15,000'), findsOneWidget);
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

    // Tappable Expenses breakdown row in This Month (Rent 35k + Utilities 12k = 47k)
    final listView = find.byType(ListView).last;
    await tester.drag(listView, const Offset(0, -300));
    await tester.pumpAndSettle();
    final expensesRow = find.text('Expenses');
    expect(expensesRow, findsOneWidget);
    expect(find.text('2 entries · Tap to view'), findsOneWidget);
    expect(find.text('Rs 47,000'), findsOneWidget);
    await tester.tap(expensesRow);
    await tester.pumpAndSettle();
    final expSheet = find.byType(BottomSheet);
    expect(find.descendant(of: expSheet, matching: find.text('Showroom Rent')), findsOneWidget);
    expect(find.descendant(of: expSheet, matching: find.text('Utilities')), findsOneWidget);
    expect(find.descendant(of: expSheet, matching: find.text('Rs 35,000')), findsOneWidget);
    expect(find.descendant(of: expSheet, matching: find.text('Rs 12,000')), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();

    await tester.drag(listView, const Offset(0, 300));
    await tester.pumpAndSettle();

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
    expect(find.text('W1 · 01–07 Dec 2026'), findsOneWidget);
    expect(find.text('Total sales (2 bikes)'), findsOneWidget);
    expect(find.text('Rs 4,05,000'), findsOneWidget);
    expect(find.text('Rs 13,000'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);

    // Tap the current week's bar for the second week of December.
    await tester.tap(find.byKey(const Key('report_bar_1')));
    await tester.pumpAndSettle();
    expect(find.text('W2 · 08–14 Dec 2026'), findsOneWidget);
    expect(find.text('Total sales (2 bikes)'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.text('Rs 40,000'), findsOneWidget);

    // Tap All reset button -> restores full This Month totals
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Rs 7,15,000'), findsOneWidget);
    expect(find.text('Rs 53,000'), findsOneWidget);

    // Select W1 then switch range to Today -> clears selected bar
    await tester.tap(find.byKey(const Key('report_bar_0')));
    await tester.pumpAndSettle();
    expect(find.text('W1 · 01–07 Dec 2026'), findsOneWidget);

    // Change range to Today
    await tester.tap(find.widgetWithText(OutlinedButton, 'This Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Today'));
    await tester.pumpAndSettle();
    expect(find.text('Saddar · 10 Dec 2026'), findsOneWidget);
    expect(find.text('Rs 3,10,000'), findsOneWidget);
    expect(find.text('W1 · 01–07 Dec 2026'), findsNothing);

    // Change range to All Time -> Tax Collected updates to Rs 1,49,400
    await tester.tap(find.widgetWithText(OutlinedButton, 'Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'All Time'));
    await tester.pumpAndSettle();
    expect(find.text('Rs 1,49,400'), findsOneWidget);

    // Select Tax Collected row -> shows separate net tax liability
    final taxRow = find.text('Tax Collected');
    await tester.ensureVisible(taxRow);
    await tester.tap(taxRow);
    await tester.pump();
    expect(find.text('Net tax liability'), findsOneWidget);
    expect(find.text('Rs 1,09,400'), findsOneWidget);

    // Download PDF follows the selected report and date range.
    final pdfBtn = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(pdfBtn, 150);
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();
    expect(find.text('PDF Preview'), findsWidgets);
    final taxSpec = tester
        .widget<PdfPreviewScreen>(
          find.byType(PdfPreviewScreen),
        )
        .spec;
    expect(taxSpec.title, 'Sales Tax Summary');
    expect(taxSpec.periodLabel, contains('All Time'));
    expect(taxSpec.summaryRows.map((row) => row.label), [
      'Opening liability',
      'Collections',
      'Cancellations',
      'Net collected',
      'Remittances',
      'Closing liability',
    ]);
    expect(taxSpec.summaryRows.map((row) => row.value), [
      'Rs 0',
      'Rs 1,67,400',
      'Rs 18,000',
      'Rs 1,49,400',
      'Rs 40,000',
      'Rs 1,09,400',
    ]);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    final stockRow = find.text('Stock Valuation');
    await tester.ensureVisible(stockRow);
    await tester.tap(stockRow);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(pdfBtn, 150);
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();

    final stockSpec = tester
        .widget<PdfPreviewScreen>(
          find.byType(PdfPreviewScreen),
        )
        .spec;
    expect(stockSpec.title, 'Stock Valuation Report');
    expect(stockSpec.summaryRows.map((row) => row.label), [
      'Bikes in stock',
      'Purchase cost',
      'Cash asking total',
    ]);
    expect(stockSpec.summaryRows[1].value, 'Rs 11,00,000');
    expect(stockSpec.sections.single.items, hasLength(5));
    expect(stockSpec.suggestedFileName, isNot(taxSpec.suggestedFileName));

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Blocking offline no-cache hides amounts
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(find.text('Rs 4,40,000'), findsNothing);
  });

  testWidgets(
      '13 Reports handles 360dp width and 1.4x text scale without overflow',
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

  test(
      'Sales & Profit PDF populates per-maker Total Profit and strips Unicode dashes',
      () async {
    final dataset = SampleFixtures.buildOwnerWorkspace();
    final asOf = DateTime(2026, 12, 10, 16, 12);
    final spec = ReportsCalculator.buildPdfSpec(
      ds: dataset,
      range: ReportRangeFilter.thisMonth,
      section: ReportSectionKind.salesAndProfit,
      asOf: asOf,
    );
    final bytes = await buildMobilePdf(spec, null);
    final raw = latin1.decode(bytes);
    final decodedStreams = <String>[];
    final streamRegex = RegExp(r'stream\r?\n([\s\S]*?)\r?\nendstream');
    for (final match in streamRegex.allMatches(raw)) {
      final chunk = latin1.encode(match.group(1)!);
      try {
        decodedStreams.add(latin1.decode(zlib.decode(chunk)));
      } catch (_) {}
    }
    final renderedText = RegExp(r'\[\(((?:\\.|[^()])*)\)\]TJ')
        .allMatches(decodedStreams.join('\n'))
        .map((m) => m.group(1)!.replaceAll(r'\(', '(').replaceAll(r'\)', ')'))
        .join(' ');
    expect(renderedText, contains('This Month (01-31 Dec 2026)'));
    expect(renderedText, contains('As of 10 Dec, 4:12 pm'));
    expect(renderedText, contains('Rs 40,000'));
    expect(renderedText, contains('Rs 16,000'));
    expect(renderedText, isNot(contains('N/A Rs 0')));
    expect(renderedText, isNot(contains('0131 Dec 2026')));
  });
}
// Authored by: Moazzam Samoo
