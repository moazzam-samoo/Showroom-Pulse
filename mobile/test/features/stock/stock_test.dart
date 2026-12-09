import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_bike_placeholder.dart';
import 'package:showroom_pulse_mobile/features/stock/bike_detail_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('19 Stock filters by status/condition, searches, preserves state across Detail, and opens PDF preview',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    final sampleAvailable = controller.currentWorkspace.dataset.availableBikes.first;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    // Open Stock from Home shortcut
    await tester.tap(find.text('Units in Stock'));
    await tester.pumpAndSettle();

    expect(find.text('Saddar · 14 bikes'), findsOneWidget);
    expect(find.text('All (14)'), findsOneWidget);
    expect(find.text('Available (5)'), findsOneWidget);
    expect(find.text('Installment (5)'), findsOneWidget);
    expect(find.text('Sold (4)'), findsOneWidget);
    expect(find.byType(SpBikePlaceholder), findsWidgets);
    expect(find.byType(Image), findsNothing);

    // Compact status filter pills (not bloated 48dp visible pills) with soft translucent fill
    final allStatusPillFinder = find.ancestor(
      of: find.text('All (14)'),
      matching: find.byType(Material),
    ).first;
    final allStatusPillSize = tester.getSize(allStatusPillFinder);
    expect(allStatusPillSize.height, lessThanOrEqualTo(38.0));
    final allStatusPillMaterial = tester.widget<Material>(allStatusPillFinder);
    expect(allStatusPillMaterial.color, isNotNull);
    expect(allStatusPillMaterial.color!.a, lessThan(0.5));

    // Compact 3-way condition segmented bar ('All', 'New', 'Used')
    expect(find.byKey(const Key('stock_condition_segment')), findsOneWidget);
    await tester.tap(find.text('New'));
    await tester.pump();
    expect(
      controller.currentWorkspace.stockConditionFilter,
      StockConditionFilter.newBike,
    );
    await tester.tap(find.text('Used'));
    await tester.pump();
    expect(
      controller.currentWorkspace.stockConditionFilter,
      StockConditionFilter.usedBike,
    );
    await tester.tap(find.text('All'));
    await tester.pump();
    expect(
      controller.currentWorkspace.stockConditionFilter,
      StockConditionFilter.all,
    );
    expect(find.text('Saddar · 14 bikes'), findsOneWidget);

    // Excludes R3 actions
    expect(find.textContaining('Add Bike'), findsNothing);
    expect(find.textContaining('In Transit'), findsNothing);
    expect(find.textContaining('Transfer'), findsNothing);

    // Filter by Available (5)
    await tester.tap(find.text('Available (5)'));
    await tester.pump();
    expect(find.text('Saddar · 5 bikes'), findsOneWidget);

    // Search by engine number -> narrows list, reset filters works on no match
    await tester.enterText(
      find.byType(TextField),
      'ZZZZ-NO-MATCH',
    );
    await tester.pump();
    expect(find.text('No matching bikes'), findsOneWidget);
    await tester.tap(find.text('Reset Filters'));
    await tester.pump();
    expect(find.text('Saddar · 14 bikes'), findsOneWidget);

    // Combine Available + engine search, open 20 Bike Detail, Back preserves filters
    await tester.tap(find.text('Available (5)'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), sampleAvailable.engineNumber);
    await tester.pump();
    expect(find.text('Saddar · 1 bike'), findsOneWidget);

    await tester.tap(find.textContaining(sampleAvailable.displayName).first);
    await tester.pumpAndSettle();
    expect(find.byType(BikeDetailScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller?.text,
      sampleAvailable.engineNumber,
    );
    expect(controller.currentWorkspace.stockStatusFilter, StockStatusFilter.available);

    // Download PDF opens PDF Preview
    await tester.tap(find.widgetWithText(ElevatedButton, 'Download PDF'));
    await tester.pumpAndSettle();
    expect(find.text('PDF Preview'), findsWidgets);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Blocking offlineNoCache hides bike prices
    controller.setSyncScenario(SyncScenario.offlineNoCache);
    await tester.pump();
    expect(find.textContaining('Rs '), findsNothing);
  });

  testWidgets('19 Stock handles 360dp width and 1.4x text scale without overflow',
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
    await tester.tap(find.text('Units in Stock'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
