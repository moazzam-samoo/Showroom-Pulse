import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/customers/customers_screen.dart';
import 'package:showroom_pulse_mobile/features/installments/installments_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/pdf/pdf_preview_screen.dart';
import 'package:showroom_pulse_mobile/features/reports/reports_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      'V1 Responsive matrix (360, 390x844, 430) with large text (1.3x, 1.6x) and reduced motion has zero overflows',
      (tester) async {
    final configs = [
      (const Size(360, 800), 1.3),
      (const Size(390, 844), 1.6),
      (const Size(430, 932), 1.3),
    ];

    for (final (size, scale) in configs) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = size;

      final controller = MockAppController()..startOwnerSession();
      await tester.pumpWidget(
        MediaQuery(
          key: ValueKey('${size.width}x${size.height}_$scale'),
          data: MediaQueryData(
            size: size,
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: ShowroomPulseApp(
            controller: controller,
            initialRoute: SpRoutes.shell,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('More'));
      await tester.pump();
      expect(tester.takeException(), isNull);

      final investRow = find.text('Investment & Capital');
      await tester.scrollUntilVisible(
        investRow,
        120,
        scrollable: find
            .descendant(
              of: find.byType(MoreScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await Scrollable.ensureVisible(
        tester.element(investRow),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(investRow);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    tester.view.reset();
  });

  testWidgets('V1 Sign In handles open soft keyboard inset without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          viewInsets: EdgeInsets.only(bottom: 280),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.signIn,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('V1 All 5 PDF entry points (13, 19, 28, 31, 44) open PDF Preview',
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

    // 1. Reports (13) -> PDF
    await tester.tap(find.text('Reports'));
    await tester.pump();
    final reportsPdf = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(
      reportsPdf,
      150,
      scrollable: find.descendant(
        of: find.byType(ReportsScreen),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      ),
    );
    await Scrollable.ensureVisible(
      tester.element(reportsPdf),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(reportsPdf);
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 2. Stock (19) -> PDF
    await tester.tap(find.text('Home'));
    await tester.pump();
    await tester.tap(find.text('Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 3. Contract Detail (28) -> PDF
    await tester.tap(find.text('Installments'));
    await tester.pumpAndSettle();
    expect(find.byType(InstallmentsScreen), findsOneWidget);
    await tester.tap(find.text('Ali Demo').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 4. Customer Profile (31) -> PDF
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
    await tester.tap(find.text('Ali Demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // 5. Investment & Capital (44) -> PDF
    final investRow = find.text('Investment & Capital');
    await tester.scrollUntilVisible(
      investRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(investRow);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.byType(PdfPreviewScreen), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
