import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/services/walkthrough_service.dart';
import 'package:tahir_showroom/app/core/widgets/app_dialog.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/investment/presentation/controllers/investment_controller.dart';
import 'package:tahir_showroom/app/features/investment/presentation/widgets/add_investment_dialog.dart';

import '../helpers/test_env.dart';

/// Framework errors found in the debug log during the 2026-12-03 manual
/// test (M1–M3 in docs/audit/MANUAL_TEST_2026-12-03.md). Any FlutterError
/// reported while these dialogs open, scroll or close fails the test.
void main() {
  // The app runs on Windows, where a Scrollbar does not get the primary
  // scroll controller automatically. Test on that platform.
  final windows = TargetPlatformVariant.only(TargetPlatform.windows);

  Future<void> setWindow(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Widget longContent() => Column(
        children: [
          for (var i = 0; i < 60; i++)
            SizedBox(height: 40, child: Text('Row $i')),
        ],
      );

  testWidgets('M2/M3: a long AppDialog opens, scrolls and closes cleanly',
      (tester) async {
    await setWindow(tester);
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) =>
                  AppDialog(title: 'Long dialog', child: longContent()),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Row 0'), findsOneWidget);

    // The always-visible thumb is attached and can be dragged.
    await tester.drag(find.text('Row 5'), const Offset(0, -600));
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable));
    expect(scrollable.position.pixels, greaterThan(0));

    await tester.tap(find.byTooltip('Close (Esc)'));
    await tester.pumpAndSettle();
    expect(find.text('Long dialog'), findsNothing);

    // Let the scrollbar's fade timers run out after the dialog is gone.
    await tester.pump(const Duration(seconds: 3));
  }, variant: windows);

  testWidgets('M1: withdrawal source checkboxes sit on their own Material',
      (tester) async {
    await setWindow(tester);
    final env = (await tester.runAsync(() async {
      final env = await TestEnv.create();
      Get.put(await WalkthroughService().init());
      Get.put(InvestmentService());
      Get.put(InvestmentController());
      return env;
    }))!;
    addTearDown(env.dispose);

    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: AddInvestmentDialog(isWithdrawal: true)),
    ));
    await tester.pump(const Duration(milliseconds: 600));

    final tiles = find.byType(CheckboxListTile);
    expect(tiles, findsNWidgets(5));

    // Each tile paints on a transparent Material inside the coloured box,
    // so its hover and click highlights are visible.
    await tester.tap(find.text('Distributedly (All Pools Proportionally)'));
    await tester.pump();
    expect(
      tester
          .widgetList<CheckboxListTile>(tiles)
          .every((tile) => tile.value == true),
      isTrue,
    );

    // InvestmentController.onInit starts a DB load it does not expose; let it
    // finish before tearDown closes the database.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
  }, variant: windows);
}
// Authored by: Moazzam Samoo
