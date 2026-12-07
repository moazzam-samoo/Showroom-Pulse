import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/utils/sp_formatters.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_bike_placeholder.dart';
import 'package:showroom_pulse_mobile/features/stock/bike_detail_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('20 Bike Detail renders placeholder, owner pricing, identifiers/papers, and excludes R3 buttons',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    final bike = controller.currentWorkspace.dataset.availableBikes.first;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Units in Stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining(bike.engineNumber).first);
    await tester.pumpAndSettle();

    expect(find.byType(BikeDetailScreen), findsOneWidget);
    expect(find.byType(SpBikePlaceholder), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('View photos on your showroom computer'), findsOneWidget);
    expect(find.text('Asking Price'), findsOneWidget);
    expect(find.text(SpFormatters.formatPkr(bike.cashSalePricePaisa)), findsOneWidget);
    expect(find.text('Purchase cost (owner)'), findsOneWidget);
    expect(find.text(SpFormatters.formatPkr(bike.purchasePricePaisa)), findsOneWidget);
    expect(find.text('Identifiers & Papers'), findsOneWidget);
    expect(find.text(bike.engineNumber), findsOneWidget);
    expect(find.text(bike.chassisNumber), findsOneWidget);
    expect(find.text(bike.papersSummary), findsOneWidget);
    expect(find.text('Transfer'), findsNothing);
    expect(find.text('Sell Bike'), findsNothing);
  });

  testWidgets('20 Bike Detail handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    final bike = controller.currentWorkspace.dataset.availableBikes.first;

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
    final targetBike = find.textContaining(bike.engineNumber).first;
    await Scrollable.ensureVisible(
      tester.element(targetBike),
      alignment: 0.3,
    );
    await tester.pumpAndSettle();
    await tester.tap(targetBike);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
