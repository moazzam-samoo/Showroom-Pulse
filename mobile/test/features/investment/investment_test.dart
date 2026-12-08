import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/utils/sp_formatters.dart';
import 'package:showroom_pulse_mobile/features/investment/investment_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/pdf/pdf_preview_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '44 Investment & Capital displays pools, separate tax liability, zero R3 writes, PDF preview, and offlineNoCache',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    final ds = controller.currentWorkspace.dataset;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump();
    final investmentRow = find.text('Investment & Capital');
    await tester.scrollUntilVisible(
      investmentRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(investmentRow);
    await tester.pumpAndSettle();

    expect(find.byType(InvestmentScreen), findsOneWidget);
    expect(find.text('Saddar'), findsOneWidget);
    expect(find.text('Total Invested Capital'), findsOneWidget);
    expect(find.text(SpFormatters.formatPkr(ds.totalInvestedPaisa)),
        findsOneWidget);
    expect(find.text('Allocated'), findsWidgets);
    expect(find.text('Returned'), findsWidgets);
    expect(find.text('Available'), findsWidgets);

    // Zero R3 write buttons & zero banned copy
    expect(find.textContaining('Add Capital'), findsNothing);
    expect(find.text('Withdraw'), findsNothing);
    expect(find.text('Loan'), findsNothing);

    final listScrollable = find.descendant(
      of: find.byType(InvestmentScreen),
      matching: find.byType(Scrollable),
    );

    await tester.scrollUntilVisible(
      find.text('Capital Pools'),
      140,
      scrollable: listScrollable,
    );
    expect(find.text('Personal'), findsOneWidget);
    expect(find.text('Partnership'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Borrowed Capital'), 140,
        scrollable: listScrollable);
    expect(find.text('Borrowed Capital'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Tax Liability'),
      140,
      scrollable: listScrollable,
    );
    expect(find.text('Net Tax Liability'), findsOneWidget);
    expect(
      find.text(SpFormatters.formatPkr(ds.netTaxLiabilityPaisa)),
      findsWidgets,
    );
    expect(
      find.text('Held separately from showroom capital and profit.'),
      findsOneWidget,
    );

    // Download PDF opens P1 PDF Preview
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(find.text('PDF Preview'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(InvestmentScreen), findsOneWidget);

    // Offline no cache hides all Rs figures
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.textContaining('Rs '), findsNothing);
  });

  testWidgets(
      '44 Investment & Capital handles 360dp width and 1.4x text scale without overflow',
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
    final investmentRow = find.text('Investment & Capital');
    await tester.scrollUntilVisible(
      investmentRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(investmentRow);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
