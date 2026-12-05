import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_subscription.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/cloud_subscription_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_banner.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/widgets/cloud_subscription_panel.dart';

import '../../helpers/pump.dart';

/// Screen 5, Cloud & Subscription (plan §4.6, W4), and the banner.
void main() {
  late CloudStatusService status;
  late int exports, turnOffs, turnedOff, pays;

  CloudSubscription sub({String paidUntil = '', bool lifetime = false, String trialEnds = '2026-12-21'}) =>
      CloudSubscription.fromDoc({
        'trialEndsAt': trialEnds,
        'deleteAt': '2026-12-26',
        'paidUntil': paidUntil,
        'planName': paidUntil.isEmpty ? '' : 'Monthly',
        'lifetime': lifetime,
      });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    status = Get.put(CloudStatusService(read: (_) async => null, every: null, clock: () => DateTime(2026, 12, 6)));
    exports = turnOffs = turnedOff = pays = 0;
  });
  tearDown(Get.reset);

  CloudSubscriptionController controller({bool payable = false}) => Get.put(CloudSubscriptionController(
        status: status,
        exportData: () async {
          exports++;
          return r'C:\Users\me\Documents\Showroom Pulse PDFs\Cloud copy.json';
        },
        turnOff: () async => turnOffs++,
        onTurnedOff: () => turnedOff++,
        onPay: payable ? () => pays++ : null,
      ));

  testWidgets('trial: title, until, days left, the banner and the Lifetime note', (tester) async {
    status.subscription.value = sub(lifetime: true);
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.text('Cloud & Subscription'), findsOneWidget);
    expect(find.text('Free trial'), findsOneWidget);
    expect(find.textContaining('Free until 20 Dec 2026'), findsOneWidget);
    expect(find.text('Trial: 15 days left'), findsOneWidget);
    expect(find.textContaining('Lifetime'), findsOneWidget);
    expect(find.textContaining('No phones paired yet'), findsOneWidget);
  });

  testWidgets('Pay / Renew calls the payment screen when there is one', (tester) async {
    status.subscription.value = sub();
    controller(payable: true);
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.tap(find.byKey(const Key('cloud.pay')));
    expect(pays, 1);
  });

  testWidgets('Export data writes the file and says where', (tester) async {
    status.subscription.value = sub();
    final c = controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.tap(find.byKey(const Key('cloud.export')));
    await tester.pump();
    expect(exports, 1);
    expect(c.message.value, contains('Cloud copy.json'));
    expect(find.textContaining('Cloud copy.json'), findsOneWidget);
  });

  testWidgets('Turn off Cloud explains what happens and needs a confirm', (tester) async {
    status.subscription.value = sub();
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    await tester.tap(find.byKey(const Key('cloud.turnOff')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.textContaining('keeps all its data'), findsOneWidget);
    expect(find.textContaining('keeps working offline'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(turnOffs, 0);
    await tester.tap(find.byKey(const Key('cloud.turnOff')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('cloud.turnOffConfirm')));
    await tester.pump(const Duration(milliseconds: 400));
    expect((turnOffs, turnedOff), (1, 1));
  });

  testWidgets('offline: the last known plan with when it was checked', (tester) async {
    status.subscription.value = sub();
    status.offline.value = true;
    controller();
    await pumpWidgetInApp(tester, const CloudSubscriptionPanel());
    expect(find.textContaining('offline'), findsWidgets);
  });

  group('banner', () {
    testWidgets('nothing when the PC is not online', (tester) async {
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.byType(Icon), findsNothing);
    });

    testWidgets('unpaid: sync stopped, the PC data is safe, Pay now', (tester) async {
      status.subscription.value = sub(trialEnds: '2026-12-01');
      controller(payable: true);
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.textContaining('Sync stopped. Pay within 20 days'), findsOneWidget);
      expect(find.textContaining('safe'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cloud.bannerPay')));
      expect(pays, 1);
    });

    testWidgets('paid with weeks left: no banner', (tester) async {
      status.subscription.value = sub(paidUntil: '2027-03-01');
      await pumpWidgetInApp(tester, const CloudBanner());
      expect(find.byType(Icon), findsNothing);
    });
  });

  for (final dark in [false, true]) {
    testWidgets('the panel fits a narrow settings area, ${dark ? 'dark' : 'light'}', (tester) async {
      status.subscription.value = sub(trialEnds: '2026-12-01', lifetime: true);
      controller(payable: true);
      await pumpWidgetInApp(tester, const CloudSubscriptionPanel(), dark: dark, size: const Size(560, 900));
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
