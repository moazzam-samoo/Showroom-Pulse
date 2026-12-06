import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/theme/app_theme.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/widgets/stock_allocation_chart.dart';

/// Dashboard stock card: its footer link opens the Inventory screen.
void main() {
  testWidgets('FULL INVENTORY AUDIT opens Inventory', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Get.testMode = true;
    await tester.pumpWidget(GetMaterialApp(
      theme: AppTheme.lightTheme,
      initialRoute: '/dashboard',
      getPages: [
        GetPage(
            name: '/dashboard',
            page: () => const Scaffold(
                body: SizedBox(
                    width: 400,
                    child: StockAllocationChart(
                        newModelsPercent: 60, newModelsCount: 6, preOwnedPercent: 40, preOwnedCount: 4)))),
        GetPage(name: '/inventory', page: () => const Scaffold(body: Text('Inventory screen'))),
      ],
    ));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('FULL INVENTORY AUDIT'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('Inventory screen'), findsOneWidget);
    addTearDown(Get.reset);
  });
}
// Authored by: Moazzam Samoo
