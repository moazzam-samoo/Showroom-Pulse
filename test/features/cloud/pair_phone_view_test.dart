import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/pair_phone_controller.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/views/pair_phone_view.dart';

import '../../helpers/pump.dart';
import 'pair_phone_controller_test.dart' show MemoryPairings;

/// Screen 4 on screen: the QR and the code together, then Allow.
void main() {
  late MemoryPairings store;
  late PairPhoneController c;
  late DateTime now;

  setUp(() {
    store = MemoryPairings();
    now = DateTime(2026, 12, 6, 10);
  });
  tearDown(Get.reset);

  Future<void> show(WidgetTester tester, {bool dark = false, Size size = const Size(1400, 900)}) async {
    c = Get.put(PairPhoneController(
      store: store,
      workspace: () async => 'ws-1',
      showroom: () => 'Ali Motors',
      phoneLimit: () async => 1,
      clock: () => now,
      pollEvery: null,
      random: Random(3),
    ));
    await c.start();
    await pumpWidgetInApp(tester, const PairPhonePanel(), dark: dark, size: size);
  }

  testWidgets('the QR and the 6 digits together, with the countdown and how to use them', (tester) async {
    await show(tester);
    final qr = tester.widget<QrImageView>(find.byType(QrImageView));
    expect(find.byType(QrImageView), findsOneWidget);
    expect(qr, isNotNull);
    final code = c.code.value;
    expect(find.text('${code.substring(0, 3)} ${code.substring(3)}'), findsOneWidget);
    expect(find.textContaining('10:00'), findsOneWidget);
    expect(find.textContaining('Scan QR'), findsWidgets);
  });

  testWidgets('the countdown moves every second on the screen (manual test: it stayed at 9:59)', (tester) async {
    await show(tester);
    expect(find.text('Valid for 10:00'), findsOneWidget);
    now = now.add(const Duration(seconds: 61));
    c.tick();
    await tester.pump();
    expect(find.text('Valid for 8:59'), findsOneWidget);
  });

  testWidgets('a phone asks: its name, Allow and Deny; Allow shows it paired', (tester) async {
    await show(tester);
    store.request(c.code.value, 'phone-1', 'Pixel 7');
    await c.pollNow();
    await tester.pump();
    expect(find.textContaining('Pixel 7'), findsWidgets);
    expect(find.byKey(const Key('pair.deny')), findsOneWidget);
    await tester.tap(find.byKey(const Key('pair.allow')));
    await tester.pump();
    expect(find.byKey(const Key('pair.paired')), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
  });

  testWidgets('expired: no QR, New code', (tester) async {
    await show(tester);
    now = now.add(const Duration(minutes: 10));
    c.tick();
    await tester.pump();
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('expired'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pair.newCode')));
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
  });

  testWidgets('a full plan with a legacy phone asks the owner to revoke it first', (tester) async {
    store.members['ws-1'] = {'p0': const PairedPhone(uid: 'p0', name: 'Old', active: true)};
    await show(tester);
    expect(find.byType(QrImageView), findsNothing);
    expect(find.textContaining('Revoke a phone'), findsOneWidget);
  });

  testWidgets('a full plan with a recognized phone still shows a replacement QR', (tester) async {
    store.members['ws-1'] = {
      'p0': const PairedPhone(uid: 'p0', name: 'Existing', active: true, phoneId: 'device-id'),
    };
    await show(tester);
    expect(find.byType(QrImageView), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('fits the smallest window, ${dark ? 'dark' : 'light'}', (tester) async {
      await show(tester, dark: dark, size: const Size(800, 600));
      expect(tester.takeException(), isNull);
      store.request(c.code.value, 'phone-1', 'A phone with a rather long name from the shop');
      await c.pollNow();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
// Authored by: Moazzam Samoo
