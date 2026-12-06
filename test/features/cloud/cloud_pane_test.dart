import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_pane.dart';

import '../../helpers/pump.dart';

/// Go Online, Pay / Renew and Pair a phone open inside Settings → Cloud
/// (the area right of the settings tabs), one after the other like an
/// onboarding, never as separate pages.
void main() {
  late List<String> made;
  late List<String> closed;
  late List<String?> payPlans;
  late int shown;
  late List<String> readied;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    made = [];
    closed = [];
    payPlans = [];
    shown = 0;
    readied = [];
    Get.put(CloudPane(
      enter: (page, planId, period) {
        made.add(page.name);
        if (page == CloudPage.pay) payPlans.add(planId);
      },
      leave: (page) => closed.add(page.name),
      pageFor: (page) => Text('panel ${page.name}'),
      ensureVisible: () => shown++,
      ready: (page) => readied.add(page.name),
      leaveDelay: Duration.zero,
    ));
  });
  tearDown(Get.reset);

  Future<void> pump(WidgetTester tester) async {
    await pumpWidgetInApp(tester, const CloudPaneHost(home: Text('cloud home')));
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('home first; Go Online opens in the same area with a Back to Cloud button', (tester) async {
    await pump(tester);
    expect(find.text('cloud home'), findsOneWidget);
    expect(find.byKey(const Key('cloud.back')), findsNothing);

    CloudPane.goOnline();
    await tester.pumpAndSettle();
    expect(find.text('panel goOnline'), findsOneWidget);
    expect(find.text('cloud home'), findsNothing);
    expect(find.byKey(const Key('cloud.back')), findsOneWidget);
    expect(made, ['goOnline']);
    expect(shown, 1, reason: 'Settings → Cloud is brought to the front');

    await tester.tap(find.byKey(const Key('cloud.back')));
    await tester.pumpAndSettle();
    expect(find.text('cloud home'), findsOneWidget);
    expect(closed, ['goOnline']);
  });

  testWidgets('from one step to the next: Go Online → Pay with the chosen plan → Pair', (tester) async {
    await pump(tester);
    CloudPane.goOnline();
    await tester.pumpAndSettle();
    CloudPane.pay('y1');
    await tester.pumpAndSettle();
    expect(find.text('panel pay'), findsOneWidget);
    expect(payPlans, ['y1']);
    CloudPane.pair();
    await tester.pumpAndSettle();
    expect(find.text('panel pair'), findsOneWidget);
    expect(closed, ['goOnline', 'pay']);
  });

  testWidgets('a flow shown again (back on Settings after another screen) gets its controller back first',
      (tester) async {
    await pump(tester);
    CloudPane.goOnline();
    await tester.pumpAndSettle();
    expect(readied, contains('goOnline'));
    readied.clear();
    // Leaving Settings disposes the page (and GetX deletes its controllers);
    // coming back builds the flow again.
    await pumpWidgetInApp(tester, const SizedBox());
    await pump(tester);
    expect(readied, ['goOnline']);
  });

  testWidgets('opening the page already shown does not close it', (tester) async {
    await pump(tester);
    CloudPane.pay();
    CloudPane.pay('m1');
    await tester.pumpAndSettle();
    expect(closed, isEmpty);
    expect(payPlans, [null, 'm1']);
  });
}
// Authored by: Moazzam Samoo
