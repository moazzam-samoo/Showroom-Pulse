import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:license_admin/license_admin.dart';
import 'package:license_admin/showroom_repository.dart';
import 'package:license_manager/src/app.dart';
import 'package:license_manager/src/manager_controller.dart';
import 'package:showroom_license/showroom_license.dart';

void main() {
  final keys = LicenseKeys.generate();
  late _SlowStore store;
  late ShowroomRepository repo;
  late ManagerController controller;

  ShowroomInput input(String name, String pc, {String phone = '0300-1234567'}) =>
      ShowroomInput(name: name, owner: 'Owner $name', phone: phone, devices: [pc]);

  Future<void> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1500, 950);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(controller.refresh);
    await tester.pumpWidget(LicenseManagerApp(controller: controller));
    await tester.pumpAndSettle();
  }

  /// Runs [action] (which may hit the store) and lets the UI settle.
  Future<void> act(WidgetTester tester, Future<void> Function() action) async {
    await tester.runAsync(action);
    await tester.pumpAndSettle();
  }

  Future<void> tapAndWait(WidgetTester tester, Finder f) async {
    await tester.runAsync(() async {
      await tester.tap(f);
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();
  }

  setUp(() async {
    store = _SlowStore();
    repo = ShowroomRepository(store,
        privateKey: keys.privateKey, clock: () => DateTime(2026, 12, 4));
    controller = ManagerController(repository: repo, publicKey: keys.publicKey);
  });

  testWidgets('the list shows counts and the most urgent showroom first',
      (tester) async {
    await tester.runAsync(() async {
      await repo.create(input('Far Motors', 'PC-A'), period: '+12m');
      await repo.create(input('Soon Autos', 'PC-B'), period: '+10d');
    });
    await pumpApp(tester);

    expect(find.descendant(of: find.byKey(const Key('count-total')), matching: find.text('2')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('count-expiringSoon')), matching: find.text('1')),
        findsOneWidget);
    final soon = tester.getTopLeft(find.text('Soon Autos')).dy;
    final far = tester.getTopLeft(find.text('Far Motors')).dy;
    expect(soon, lessThan(far));
    expect(find.text('10 days left'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filter-renewalDue')));
    await tester.pumpAndSettle();
    expect(find.text('Far Motors'), findsNothing);
    expect(find.text('Soon Autos'), findsWidgets);
  });

  testWidgets('search matches name, owner, phone or PC id', (tester) async {
    await tester.runAsync(() async {
      await repo.create(input('Far Motors', 'PC-A'), period: '+12m');
      await repo.create(input('Soon Autos', 'PC-B'), period: '+10d');
    });
    await pumpApp(tester);
    await tester.enterText(find.byKey(const Key('search')), 'pc-b');
    await tester.pumpAndSettle();
    expect(find.text('Far Motors'), findsNothing);
    expect(find.text('Soon Autos'), findsWidgets);
  });

  testWidgets('a new showroom is created, published and selected', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('newShowroom')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-name')), 'Tahir Motors');
    await tester.enterText(find.byKey(const Key('f-owner')), 'Tahir');
    await tester.enterText(find.byKey(const Key('f-phone')), '0300-1112223');
    await tester.enterText(find.byKey(const Key('f-devices')), 'pc-new-1\nPC-NEW-2');
    await tester.enterText(find.byKey(const Key('f-amount')), '15000');
    await tapAndWait(tester, find.byKey(const Key('f-save')));

    expect(find.byKey(const Key('detail-name')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('detail-name'))).data, 'Tahir Motors');
    expect(find.text('04 Dec 2027'), findsWidgets);
    expect(store.docs.keys, containsAll(['licenses/PC-NEW-1', 'licenses/PC-NEW-2']));
    expect(find.textContaining('Rs 15,000'), findsOneWidget, reason: 'history shows the payment');
  });

  Future<void> pickDate(WidgetTester tester, String mmddyyyy) async {
    await tester.tap(find.descendant(
        of: find.byType(DatePickerDialog), matching: find.byIcon(Icons.edit_outlined)));
    await tester.pumpAndSettle();
    final field = find.descendant(of: find.byType(DatePickerDialog), matching: find.byType(TextField));
    await tester.enterText(field, mmddyyyy);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  testWidgets('a new showroom can run for 3 years', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('newShowroom')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-name')), 'Long Motors');
    await tester.enterText(find.byKey(const Key('f-devices')), 'PC-L');
    for (final k in ['p-24m', 'p-36m', 'p-48m', 'p-60m']) {
      expect(find.byKey(Key(k)), findsOneWidget, reason: k);
    }
    await tester.tap(find.byKey(const Key('p-36m')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('04 Dec 2029')),
        findsOneWidget);
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    final token = store.docs['licenses/PC-L']!['token'] as String;
    expect(LicenseToken.verify(token, keys.publicKey).validUntil, DateTime.utc(2029, 12, 4));
  });

  testWidgets('Lifetime: offline plan to the lifetime date; the Plan menu says Lifetime', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('newShowroom')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-name')), 'Forever Motors');
    await tester.enterText(find.byKey(const Key('f-devices')), 'PC-F');
    await tester.tap(find.byKey(const Key('p-lifetime')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('Lifetime')),
        findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('f-plan')), matching: find.text('Offline')), findsOneWidget,
        reason: 'Lifetime switched the plan to offline');
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    final data = LicenseToken.verify(store.docs['licenses/PC-F']!['token'] as String, keys.publicKey);
    expect((data.plan, data.validUntil, data.isLifetime), (LicensePlan.offline, LicenseData.lifetimeUntil, true));
  });

  testWidgets('a new showroom can end on a chosen date', (tester) async {
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('newShowroom')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-name')), 'Date Motors');
    await tester.enterText(find.byKey(const Key('f-devices')), 'PC-D');
    await tester.tap(find.byKey(const Key('p-custom')));
    await tester.pumpAndSettle();
    await pickDate(tester, '03/15/2027');
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('15 Mar 2027')),
        findsOneWidget);
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    final token = store.docs['licenses/PC-D']!['token'] as String;
    expect(LicenseToken.verify(token, keys.publicKey).validUntil, DateTime.utc(2027, 3, 15));
  });

  testWidgets('renew offers 2 to 5 years and a chosen date', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('renew')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('p-60m')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('04 Jan 2032')),
        findsOneWidget, reason: '5 years after the current end date');
    await tester.tap(find.byKey(const Key('p-custom')));
    await tester.pumpAndSettle();
    await pickDate(tester, '06/30/2028');
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('30 Jun 2028')),
        findsOneWidget);
    await tapAndWait(tester, find.byKey(const Key('r-confirm')));
    final token = store.docs['licenses/PC-A']!['token'] as String;
    expect(LicenseToken.verify(token, keys.publicKey).validUntil, DateTime.utc(2028, 6, 30));
  });

  testWidgets('a PC already used by another showroom is refused in the form',
      (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+12m'));
    await pumpApp(tester);
    await tester.tap(find.byKey(const Key('newShowroom')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-name')), 'Copy Cat');
    await tester.enterText(find.byKey(const Key('f-devices')), 'pc-a');
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    expect(find.byKey(const Key('f-error')), findsOneWidget);
    expect(find.textContaining('already belongs to Far Motors'), findsOneWidget);
    expect(find.byKey(const Key('f-save')), findsOneWidget, reason: 'the form stays open');
  });

  testWidgets('renew +12 months shows the new date before confirming', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('renew')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('p-12m')));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byKey(const Key('p-preview')), matching: find.textContaining('04 Jan 2028')),
        findsOneWidget);
    await tester.enterText(find.byKey(const Key('r-amount')), '12000');
    await tester.enterText(find.byKey(const Key('r-note')), 'JazzCash');
    await tapAndWait(tester, find.byKey(const Key('r-confirm')));

    final token = store.docs['licenses/PC-A']!['token'] as String;
    expect(LicenseToken.verify(token, keys.publicKey).validUntil, DateTime.utc(2028, 1, 4));
    expect(find.textContaining('JazzCash'), findsOneWidget);
    expect(find.text('Renewed'), findsOneWidget);
  });

  testWidgets('copy code puts the license code on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+1m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copyCode')));
    await tester.pumpAndSettle();
    expect(copied, startsWith('SPL1.'));
  });

  testWidgets('disable asks first, then marks the showroom disabled', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+12m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('disable')));
    await tester.pumpAndSettle();
    await tapAndWait(tester, find.byKey(const Key('d-confirm')));
    expect(find.descendant(of: find.byKey(const Key('detail-status')), matching: find.text('Disabled')),
        findsOneWidget);
  });

  testWidgets('old PCs can be moved into a new showroom', (tester) async {
    await act(tester, () => store.set('allowed_devices/OLD-PC-7', {'active': true}));
    await pumpApp(tester);
    expect(find.byKey(const Key('legacy-OLD-PC-7')), findsOneWidget);
    await tester.tap(find.byKey(const Key('move-OLD-PC-7')));
    await tester.pumpAndSettle();
    final devices = tester.widget<TextField>(find.byKey(const Key('f-devices')));
    expect(devices.controller!.text, 'OLD-PC-7');
    await tester.enterText(find.byKey(const Key('f-name')), 'Old Client');
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    expect(find.byKey(const Key('legacy-OLD-PC-7')), findsNothing);
    expect(store.docs.containsKey('licenses/OLD-PC-7'), isTrue);
  });

  testWidgets('a menu opened while saving does not break the save; the form closes', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+12m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit')));
    await tester.pumpAndSettle();

    final gate = Completer<void>();
    store.gate = gate;
    await tester.tap(find.byKey(const Key('f-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('f-plan')), warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 500)); // the menu opens; the save spinner keeps running
    expect(find.text('Online (sync, branches)'), findsWidgets, reason: 'the menu is open');

    await tester.runAsync(() async {
      gate.complete();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('f-save')), findsNothing);
    expect(find.text('Online (sync, branches)'), findsNothing, reason: 'the menu closed too');
  });

  testWidgets('edit adds a PC and keeps the end date', (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+12m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('edit')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('f-devices')), 'PC-A\nPC-Z');
    await tapAndWait(tester, find.byKey(const Key('f-save')));
    final token = store.docs['licenses/PC-Z']!['token'] as String;
    expect(LicenseToken.verify(token, keys.publicKey).validUntil, DateTime.utc(2027, 12, 4));
  });
  testWidgets('delete needs the showroom name typed, then removes everything',
      (tester) async {
    await tester.runAsync(() => repo.create(input('Far Motors', 'PC-A'), period: '+12m'));
    await pumpApp(tester);
    await tester.tap(find.text('Far Motors').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete')));
    await tester.pumpAndSettle();

    final confirm = find.byKey(const Key('del-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull,
        reason: 'disabled until the name is typed');
    await tester.enterText(find.byKey(const Key('del-name')), 'far motors');
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
    await tapAndWait(tester, confirm);

    expect(find.text('Far Motors'), findsNothing);
    expect(store.docs.keys.where((k) => k.contains('PC-A') || k.startsWith('showrooms/')), isEmpty);
  });
}
// Authored by: Moazzam Samoo

/// A store whose writes can be held, as a slow network would.
class _SlowStore extends MemoryDocStore {
  Completer<void>? gate;

  @override
  Future<void> set(String path, Map<String, Object?> data) async {
    final g = gate;
    if (g != null) {
      gate = null;
      await g.future;
    }
    return super.set(path, data);
  }
}
