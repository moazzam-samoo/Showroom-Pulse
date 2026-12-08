import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/features/pdf/pdf_preview_screen.dart';
import 'package:showroom_pulse_mobile/features/reports/reports_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      'P1 PDF Preview handles Owner Save cancel, failure/retry, success, and simulated Share sheet',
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

    final pdfBtn = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(
      pdfBtn,
      150,
      scrollable: find.descendant(
        of: find.byType(ReportsScreen),
        matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down),
      ),
    );
    await Scrollable.ensureVisible(
      tester.element(pdfBtn),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();

    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(find.text('PDF Preview'), findsOneWidget);
    expect(find.text('Sample Motors'), findsOneWidget);
    expect(find.text('Saddar'), findsWidgets);
    expect(find.textContaining('As of '), findsOneWidget);

    // Save PDF -> Cancel
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save PDF'));
    await tester.pumpAndSettle();
    expect(find.text('Try Saving a PDF'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Save cancelled'), findsOneWidget);

    // Save PDF -> simulated fail + Retry -> success
    controller.setSimulatePdfSaveFailure(true);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Downloads / ShowroomPulse'));
    await tester.pumpAndSettle();
    expect(find.textContaining('The example could not save'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    controller.setSimulatePdfSaveFailure(false);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Downloads / ShowroomPulse'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Save example complete'), findsOneWidget);
    expect(find.textContaining('Downloads / ShowroomPulse'), findsOneWidget);

    // Share sheet
    await tester.tap(find.widgetWithText(OutlinedButton, 'Share'));
    await tester.pumpAndSettle();
    expect(find.text('Try Sharing a PDF'), findsOneWidget);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sharing example complete'), findsOneWidget);
  });

  testWidgets(
      'P1 PDF Preview disables Save and Share with clear explanation in Demo mode',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startDemo();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Reports'));
    await tester.pump();
    final pdfBtn = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(
      pdfBtn,
      150,
      scrollable: find.descendant(
        of: find.byType(ReportsScreen),
        matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down),
      ),
    );
    await Scrollable.ensureVisible(
      tester.element(pdfBtn),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();

    expect(find.byType(PdfPreviewScreen), findsOneWidget);
    expect(
      find.textContaining('You can view this sample PDF here'),
      findsOneWidget,
    );

    final saveBtn = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Save PDF'),
    );
    final shareBtn = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Share'),
    );
    expect(saveBtn.onPressed, isNull);
    expect(shareBtn.onPressed, isNull);
  });

  testWidgets(
      'P1 PDF Preview shows unavailable state when offlineNoCache and handles 360dp + 1.4x scale',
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
    final pdfBtn = find.widgetWithText(ElevatedButton, 'Download PDF');
    await tester.scrollUntilVisible(
      pdfBtn,
      150,
      scrollable: find.descendant(
        of: find.byType(ReportsScreen),
        matching: find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down),
      ),
    );
    await Scrollable.ensureVisible(
      tester.element(pdfBtn),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
    await tester.tap(pdfBtn);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.text('PDF preview unavailable'), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
