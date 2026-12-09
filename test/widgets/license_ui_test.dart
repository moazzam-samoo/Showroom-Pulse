import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/license/license_banner.dart';
import 'package:tahir_showroom/app/core/license/license_links.dart';
import 'package:tahir_showroom/app/core/license/license_settings_view.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

import '../helpers/pump.dart';

void main() {
  final keys = LicenseKeys.generate();
  var now = DateTime(2027, 1, 1);

  String token(DateTime until,
          {String id = 'LIC-1', bool suspended = false, bool trial = false}) =>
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
          trial: trial,
        ),
        keys.privateKey,
      );

  Future<void> install(WidgetTester tester, DateTime until,
      {bool suspended = false, bool trial = false}) async {
    await tester.runAsync(() async {
      await SignedLicense.load('PC-1', online: false);
      await SignedLicense.install(token(until, suspended: suspended, trial: trial));
    });
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 1);
    SignedLicense.publicKey = keys.publicKey;
    SignedLicense.clock = () => now;
    SignedLicense.fetchRemote = (_) async => null;
    LicenseLinks.loadPrices = () async => const LicensePrices();
  });
  tearDown(SignedLicense.resetForTest);

  group('free trial', () {
    final opened = <Uri>[];
    setUp(() {
      opened.clear();
      LicenseLinks.open = (u) async => opened.add(u);
    });

    testWidgets('banner counts the trial days left', (tester) async {
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('Free trial: 14 days left'), findsOneWidget);
      expect(find.text('Extend trial'), findsOneWidget);
      expect(find.text('Buy Lifetime'), findsOneWidget);
    });

    testWidgets('no grace: read-only the day after the trial ends', (tester) async {
      now = DateTime(2027, 1, 16);
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const LicenseBanner());
      expect(find.textContaining('free trial ended on 15 Jan 2027'), findsOneWidget);
      expect(find.textContaining('before the app turns read-only'), findsNothing);
    });

    testWidgets('Extend and Buy Lifetime open the website with the PC ID',
        (tester) async {
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const LicenseBanner());
      await tester.tap(find.byKey(const Key('licenseBanner.extend')));
      await tester.tap(find.byKey(const Key('licenseBanner.lifetime')));
      expect(opened.map((u) => u.queryParameters['topic']), ['extend', 'lifetime']);
      expect(opened.first.queryParameters['pc'], SignedLicense.deviceId);
      expect(opened.first.path, '/contact/');
    });

    testWidgets('settings shows the trial plan, days left and no grace',
        (tester) async {
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const SizedBox(height: 860, child: LicenseSettingsView()));
      expect(find.textContaining('Free trial ·'), findsOneWidget);
      expect(find.byKey(const Key('license.trialDaysLeft')), findsOneWidget);
      expect(find.text('16 Jan 2027'), findsOneWidget); // read-only starts
      await tester.tap(find.byKey(const Key('license.lifetime')));
      expect(opened.single.queryParameters['topic'], 'lifetime');
    });
  });

  group('prices (WL04)', () {
    final opened = <Uri>[];
    setUp(() {
      opened.clear();
      LicenseLinks.open = (u) async => opened.add(u);
    });

    testWidgets('online: extension and Lifetime prices from billing/config', (tester) async {
      LicenseLinks.loadPrices = () async => LicensePrices.fromConfig({
            'lifetimePricePkr': 15000,
            'extensions': {'monthly': 1500, 'sixMonths': 0, 'yearly': 12000},
            'whatsapp': '0300-1112223',
          });
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const SizedBox(height: 1200, child: LicenseSettingsView()));
      await tester.pumpAndSettle();
      expect(find.text('1 month Rs. 1,500 · 1 year Rs. 12,000'), findsOneWidget);
      expect(find.text('Rs. 15,000 once, works offline'), findsOneWidget);
      await tester.tap(find.byKey(const Key('license.whatsApp')));
      expect(opened.single.host, 'wa.me');
      expect(opened.single.path, '/923001112223');
      expect(Uri.decodeComponent(opened.single.query), contains(SignedLicense.deviceId));
    });

    testWidgets('offline: no prices, the built-in WhatsApp number', (tester) async {
      LicenseLinks.loadPrices = () async => const LicensePrices();
      await install(tester, DateTime.utc(2027, 1, 15), trial: true);
      await pumpWidgetInApp(tester, const SizedBox(height: 1200, child: LicenseSettingsView()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('license.pricesOffline')), findsOneWidget);
      expect(find.text('Message on WhatsApp'), findsOneWidget);
      expect(find.textContaining(LicenseLinks.defaultWhatsApp), findsNothing, reason: 'the number is not shown');
      await tester.tap(find.byKey(const Key('license.whatsApp')));
      expect(opened.single.path, '/${LicenseLinks.toE164(LicenseLinks.defaultWhatsApp)}');
    });

    testWidgets('a Lifetime license is not offered Lifetime', (tester) async {
      LicenseLinks.loadPrices = () async => LicensePrices.fromConfig({'lifetimePricePkr': 15000});
      await tester.runAsync(() async {
        await SignedLicense.load('PC-1', online: false);
        await SignedLicense.install(LicenseToken.sign(
            LicenseData(
              licenseId: 'LIC-L',
              showroom: 'Demo Motors',
              devices: const ['PC-1'],
              plan: LicensePlan.offline,
              branches: 1,
              features: const [],
              issuedAt: DateTime.utc(2026, 12, 1),
              validUntil: LicenseData.lifetimeUntil,
            ),
            keys.privateKey));
      });
      await pumpWidgetInApp(tester, const SizedBox(height: 1200, child: LicenseSettingsView()));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('license.priceLifetime')), findsNothing);
      expect(find.byKey(const Key('license.lifetime')), findsNothing);
      expect(find.text('Ask on WhatsApp'), findsOneWidget);
    });
  });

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
