import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/license/license_links.dart';
import 'package:tahir_showroom/app/core/license/unauthorized_screen.dart';

/// WL01 / WL02 (plan §12.7): the blocked screen opens the website or WhatsApp
/// with the PC ID, never sends anything itself, and opens the app by itself.
void main() {
  const pc = 'E5B8A756-64CE-40C9-9846-745D225D9E8C';
  late List<Uri> opened;

  setUp(() {
    opened = [];
    LicenseLinks.open = (uri) async => opened.add(uri);
    LicenseLinks.loadWhatsApp = () async => '0300-1112223';
  });

  Future<void> pump(WidgetTester tester,
      {LicenseRetry? onRetry, VoidCallback? onAuthorized, bool offline = false, String deviceId = pc}) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      home: UnauthorizedScreen(
        deviceId: deviceId,
        needsInternet: offline,
        onRetry: onRetry,
        onAuthorized: onAuthorized,
        checkEvery: const Duration(seconds: 60),
      ),
    ));
    await tester.pump();
  }

  test('links carry the PC ID URL-encoded and the right topic', () {
    expect(LicenseLinks.request(pc).toString(), 'https://showroompulse.web.app/contact/?pc=$pc&topic=trial');
    expect(LicenseLinks.request('A B&C', topic: 'extend').toString(),
        'https://showroompulse.web.app/contact/?pc=A+B%26C&topic=extend');
    final wa = LicenseLinks.whatsApp(pc, number: '0323-2224008', topic: 'lifetime');
    expect(wa.toString(), startsWith('https://wa.me/923232224008?text='));
    expect(Uri.decodeComponent(wa.query), contains('PC ID: $pc'));
    expect(Uri.decodeComponent(wa.query), contains('Lifetime'));
  });

  testWidgets('shows the PC ID, copies it, and opens the website request with it', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    await pump(tester);
    expect(find.text('This PC needs a license'), findsOneWidget);
    expect(find.text(pc), findsOneWidget);
    await tester.tap(find.byKey(const Key('copyPcId')));
    await tester.pump();
    expect(copied, pc);
    await tester.tap(find.byKey(const Key('requestOnWebsite')));
    await tester.pump();
    expect(opened.single, LicenseLinks.request(pc));
    expect(find.text('Waiting for approval'), findsOneWidget, reason: 'WL02 after the website opened');
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('WhatsApp uses the number from billing/config and the PC ID', (tester) async {
    await pump(tester);
    await tester.pump();
    expect(find.text('Message on WhatsApp'), findsOneWidget);
    expect(find.textContaining('0300-1112223'), findsNothing, reason: 'the number is not shown');
    await tester.tap(find.byKey(const Key('openWhatsApp')));
    await tester.pump();
    expect(opened.single.toString(), startsWith('https://wa.me/923001112223?text='));
    expect(Uri.decodeComponent(opened.single.query), contains(pc));
  });

  testWidgets('checks every minute on its own and opens the app when the license arrives', (tester) async {
    var calls = 0;
    var opens = 0;
    await pump(tester, onRetry: () async {
      calls++;
      return (authorized: calls >= 2, deviceId: pc, needsInternet: false);
    }, onAuthorized: () => opens++);
    await tester.pump(const Duration(seconds: 61));
    await tester.pump();
    expect((calls, opens), (1, 0));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump();
    expect((calls, opens), (2, 1));
    await tester.pump(const Duration(seconds: 120));
    expect(calls, 2, reason: 'stops checking once open');
  });

  testWidgets('Check again tells when nothing is approved yet, or when offline', (tester) async {
    var offline = false;
    await pump(tester, onRetry: () async => (authorized: false, deviceId: pc, needsInternet: offline));
    await tester.tap(find.byKey(const Key('checkAgain')));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('No license yet'), findsOneWidget);
    offline = true;
    await tester.pump(const Duration(seconds: 5));
    await tester.tap(find.byKey(const Key('checkAgain')));
    await tester.pump();
    await tester.pump();
    expect(find.byKey(const Key('offlineNote')), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('an unreadable PC ID offers no link with a wrong ID', (tester) async {
    await pump(tester, deviceId: 'UNKNOWN_DEVICE_ID');
    await tester.tap(find.byKey(const Key('requestOnWebsite')));
    await tester.pump();
    expect(opened, isEmpty);
    expect(find.textContaining('could not be identified'), findsOneWidget);
  });
}

// Authored by: Moazzam Samoo
