import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/theme/sp_theme.dart';
import 'package:showroom_pulse_mobile/state/app_state_scope.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

Future<MockAppController> pumpMobileWidget(
  WidgetTester tester, {
  required Widget child,
  MockAppController? controller,
  Size size = const Size(390, 844),
  double textScale = 1.0,
  bool disableAnimations = false,
  EdgeInsets viewInsets = EdgeInsets.zero,
}) async {
  final ctrl = controller ?? MockAppController();
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    AppStateScope(
      controller: ctrl,
      child: MaterialApp(
        theme: SpTheme.light(),
        builder: (context, inner) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: disableAnimations,
              viewInsets: viewInsets,
            ),
            child: inner!,
          );
        },
        home: child,
      ),
    ),
  );
  await tester.pump();
  return ctrl;
}
// Authored by: Moazzam Samoo
