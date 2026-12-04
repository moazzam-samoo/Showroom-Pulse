import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/license/license_banner.dart';
import 'package:tahir_showroom/app/core/license/license_settings_view.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

import '../helpers/pump.dart';

void main() {
  final keys = LicenseKeys.generate();
  var now = DateTime(2027, 1, 1);

  String token(DateTime until, {String id = 'LIC-1', bool suspended = false}) =>
      LicenseToken.sign(
        LicenseData(
          licenseId: id,
          showroom: 'Demo Motors',
          devices: const ['PC-1'],
          plan: LicensePlan.online,
          branches: 3,
          features: const ['custom-report'],
          issuedAt: DateTime.utc(2026, 12, 1),
          validUntil: until,
          suspended: suspended,
        ),
        keys.privateKey,
      );

  Future<void> install(WidgetTester tester, DateTime until, {bool suspended = false}) async {
    await tester.runAsync(() async {
      await SignedLicense.load('PC-1', online: false);
      await SignedLicense.install(token(until, suspended: suspended));
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 1);
    SignedLicense.publicKey = keys.publicKey;
    SignedLicense.clock = () => now;
    SignedLicense.fetchRemote = (_) async => null;
  });
  tearDown(SignedLicense.resetForTest);

  group('banner', () {
    testWidgets('hidden while more than 15 days are left', (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31));
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.byKey(const Key('licenseBanner')), findsNothing);
    });

    testWidgets('warns 15 days before expiry', (tester) async {
      await install(tester, DateTime.utc(2027, 1, 10));
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('expires on 10 Jan 2027 (9 days left)'),
          findsOneWidget);
    });

    testWidgets('counts down the grace days after expiry', (tester) async {
      now = DateTime(2027, 1, 5);
      await install(tester, DateTime.utc(2027, 1, 1));
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('expired on 01 Jan 2027'), findsOneWidget);
      expect(find.textContaining('12 days left before the app turns read-only'),
          findsOneWidget);
    });

    testWidgets('a suspended license says so, with no made-up expiry date',
        (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31), suspended: true);
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('suspended by your provider'), findsOneWidget);
      expect(find.textContaining('expired'), findsNothing);
    });

    testWidgets('says read-only after grace', (tester) async {
      now = DateTime(2027, 3, 1);
      await install(tester, DateTime.utc(2027, 1, 1));
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('Read-only'), findsOneWidget);
    });
  });

  group('settings', () {
    testWidgets('shows plan, branches, features, expiry and this PC id',
        (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Demo Motors'), findsOneWidget);
      expect(find.text('Online · 3 branches'), findsOneWidget);
      expect(find.text('custom-report'), findsOneWidget);
      expect(find.text('31 Dec 2027'), findsOneWidget);
      expect(find.text('PC-1'), findsOneWidget);
    });

    testWidgets('before read-only it says when read-only starts', (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.text('Read-only starts'), findsOneWidget);
      expect(find.text('16 Jan 2028'), findsOneWidget);
    });

    testWidgets('once read-only it says since when', (tester) async {
      now = DateTime(2027, 3, 1);
      await install(tester, DateTime.utc(2027, 1, 1));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.text('Read-only since'), findsOneWidget);
      expect(find.text('17 Jan 2027'), findsOneWidget);
      expect(find.text('Read-only starts'), findsNothing);
    });

    testWidgets('a suspended license shows Suspended and keeps the paid end date',
        (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31), suspended: true);
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.text('Suspended'), findsOneWidget);
      expect(find.text('31 Dec 2027'), findsOneWidget);
      expect(find.textContaining('Read-only s'), findsNothing,
          reason: 'no read-only date: the provider decides when it ends');
      expect(find.textContaining('suspended by your provider'), findsOneWidget);
    });

    testWidgets('without a signed license it explains the old activation',
        (tester) async {
      await tester.runAsync(() => SignedLicense.load('PC-1', online: false));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.textContaining('older activation'), findsOneWidget);
    });

    testWidgets('pasting a renewal code updates the screen', (tester) async {
      now = DateTime(2027, 3, 1);
      await install(tester, DateTime.utc(2027, 1, 1));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.text('Read-only'), findsOneWidget);

      await tester.tap(find.byKey(const Key('enterLicenseCode')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('licenseCodeField')),
          token(DateTime.utc(2028, 3, 1), id: 'LIC-2'));
      await tester.runAsync(() async {
        await tester.tap(find.text('Activate'));
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pumpAndSettle();
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('LIC-2'), findsOneWidget);
    });

    testWidgets('a wrong code shows why and changes nothing', (tester) async {
      await install(tester, DateTime.utc(2027, 12, 31));
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      await tester.tap(find.byKey(const Key('enterLicenseCode')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('licenseCodeField')), 'hello');
      await tester.runAsync(() async {
        await tester.tap(find.text('Activate'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(find.byKey(const Key('licenseCodeError')), findsOneWidget);
      expect(find.textContaining('not a Showroom Pulse license code'),
          findsOneWidget);
    });
  });
}
// Authored by: Moazzam Samoo
