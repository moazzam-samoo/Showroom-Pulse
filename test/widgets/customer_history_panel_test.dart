import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/theme/app_theme.dart';
import 'package:tahir_showroom/app/features/customers/presentation/controllers/customers_controller.dart';
import 'package:tahir_showroom/app/features/customers/presentation/widgets/customer_history_panel.dart';

import '../helpers/test_env.dart';

/// The panel is placed like in the Customers screen:
/// Row > Expanded > Container > CustomerHistoryPanel.
/// It used to return its own `Expanded`, which is not allowed inside a
/// Container (Flutter: "Incorrect use of ParentDataWidget").
void main() {
  testWidgets('CustomerHistoryPanel can sit inside Expanded > Container without a layout error',
      (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    late TestEnv env;
    await tester.runAsync(() async {
      env = await TestEnv.create();
      await env.addCustomer();
    });
    // Create the controller inside runAsync: its DB queries must run in real
    // time. Started in the test's fake-time zone they never finish and
    // closing the DB at the end would hang.
    await tester.runAsync(() async {
      Get.put(CustomersController());
      await Future.delayed(const Duration(milliseconds: 500));
    });

    final errors = <FlutterErrorDetails>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) errors.add(d);
    };
    addTearDown(() => FlutterError.onError = old);

    await tester.pumpWidget(GetMaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Row(children: [
          Expanded(
            child: Container(child: const CustomerHistoryPanel()),
          ),
        ]),
      ),
    ));
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 300));

    FlutterError.onError = old;
    expect(errors.map((e) => e.exceptionAsString().split('\n').first), isEmpty);

    // Let the controller finish its queries, remove the widget and the
    // controller, and only then close the DB (closing it under a running
    // query makes the test hang).
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 500)));
    await tester.pumpWidget(const SizedBox());
    Get.delete<CustomersController>(force: true);
    await tester.runAsync(env.dispose);
  });
}
