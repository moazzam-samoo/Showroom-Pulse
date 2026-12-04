import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/widgets/color_skin_selector.dart';

/// Seen in the debug log on 2026-12-04: closing a form with the colour
/// picker called setState from dispose ("_lifecycleState != defunct").
void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: Center(child: child)));

  testWidgets('removing the picker reports no framework error', (tester) async {
    await tester.pumpWidget(host(ColorSkinSelector(onChanged: (_) {})));
    await tester.pumpWidget(host(const SizedBox()));
    expect(tester.takeException(), isNull);
  });

  testWidgets('removing it while the list is open also closes the list',
      (tester) async {
    await tester.pumpWidget(host(ColorSkinSelector(onChanged: (_) {})));
    await tester.tap(find.byType(ColorSkinSelector));
    await tester.pumpAndSettle();
    expect(find.text('Black'), findsOneWidget);

    await tester.pumpWidget(host(const SizedBox()));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Black'), findsNothing);
  });
}
// Authored by: Moazzam Samoo
