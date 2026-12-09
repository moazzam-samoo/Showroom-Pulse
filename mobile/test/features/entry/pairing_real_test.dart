import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_buttons.dart';
import 'package:showroom_pulse_mobile/data/cloud/pairing_client.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/features/entry/qr_scanner.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

/// 03 Enter Pairing Code and 09 Device Access against a fake PC (plan Task 2).
void main() {
  late _FakePc pc;
  late SessionStore sessions;

  setUp(() {
    pc = _FakePc();
    sessions = SessionStore.memory();
  });

  MockAppController controller({QrScanner? qr}) => MockAppController(
        pairing: pc,
        sessions: sessions,
        deviceModel: () async => 'SM-A175F',
        qrScanner: qr ?? const SampleQrScanner(),
      );

  /// Lets the screens' short delays and the fake's futures finish, without
  /// reaching the first 3 s poll.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  Future<MockAppController> open(WidgetTester tester, String route, {MockAppController? c}) async {
    final app = c ?? controller();
    await tester.pumpWidget(ShowroomPulseApp(controller: app, initialRoute: route, splashDelay: Duration.zero));
    await tester.pump();
    await tester.pump();
    return app;
  }

  Future<void> typeAndVerify(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(TextField).last, code);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Verify Pairing Code'));
    await settle(tester);
  }

  Future<void> checkStatus(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(ElevatedButton, 'Check status'));
    await settle(tester);
  }

  Finder signInText() => find.byWidgetPredicate(
      (w) => w is Text && (w.data ?? w.textSpan?.toPlainText() ?? '').toLowerCase().contains('sign in'));

  testWidgets('Welcome has no Sign In button and Enter Pairing Code is the primary button', (tester) async {
    await open(tester, SpRoutes.welcome);
    expect(signInText(), findsNothing);
    expect(find.widgetWithText(SpPrimaryButton, 'Enter Pairing Code'), findsOneWidget);
    expect(find.text('View Demo'), findsOneWidget);
  });

  testWidgets('no screen offers a way to the email sign in', (tester) async {
    await open(tester, SpRoutes.pairing);
    expect(signInText(), findsNothing, reason: '03');
    await tester.tap(find.text('Scan QR'));
    await tester.pump();
    expect(signInText(), findsNothing, reason: '03 QR');

    for (final status in PairingStatus.values) {
      final c = controller()..setPairingStatus(status);
      await open(tester, SpRoutes.deviceAccess, c: c);
      expect(signInText(), findsNothing, reason: '09 $status');
      expect(find.text('Switch account'), findsNothing);
    }
    for (final scenario in WorkspaceAccessScenario.values) {
      final c = controller()..workspaceScenario = scenario;
      await open(tester, SpRoutes.workspace, c: c);
      expect(signInText(), findsNothing, reason: '08 $scenario');
    }
  });

  testWidgets('phone name is prefilled with the device model', (tester) async {
    await open(tester, SpRoutes.pairing);
    expect(find.widgetWithText(TextField, 'SM-A175F'), findsOneWidget);
  });

  testWidgets('valid code goes to 09 Pending without a countdown', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    expect(find.text('Device Access'), findsOneWidget);
    expect(find.text('Pending approval'), findsOneWidget);
    expect(find.text('Waiting for the PC to Allow'), findsWidgets);
    expect(find.text('Parity Motors'), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d+:\d\d')), findsNothing, reason: 'no countdown');
    expect(pc.asked, ['123456/SM-A175F']);
  });

  testWidgets('wrong codes show their errors', (tester) async {
    await open(tester, SpRoutes.pairing);
    pc.askResult = const AskUnknownCode();
    await typeAndVerify(tester, '999999');
    expect(find.text('Enter a valid 6-digit pairing code from your branch PC.'), findsOneWidget);
    pc.askResult = const AskUsedOrExpired();
    await typeAndVerify(tester, '123456');
    expect(find.text('This code was already used or has expired. Make a new code on the PC.'), findsOneWidget);
    pc.askResult = const AskOffline();
    await typeAndVerify(tester, '123456');
    expect(find.text('No internet connection. Connect to pair this phone.'), findsOneWidget);
    expect(sessions.pendingPairing, isNull, reason: 'a refused code leaves nothing to resume');
  });

  testWidgets('waiting longer than 10 minutes still waits', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    await tester.pump(const Duration(minutes: 11));
    await tester.pump();
    expect(find.text('Pending approval'), findsOneWidget);
    pc.decisionResult = const DecisionPaired('ws-1', 'Parity Motors');
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    await tester.pump();
    expect(find.text('Approved'), findsOneWidget);
  });

  testWidgets('paired and active shows Approved with pairedAt and the showroom', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisionResult = const DecisionPaired('ws-1', 'Parity Motors');
    await checkStatus(tester);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Allowed by Windows PC · 10 Dec, 10:30 am'), findsOneWidget);
    expect(find.text('Parity Motors'), findsOneWidget);
  });

  testWidgets('Continue saves the session and opens App Lock setup', (tester) async {
    final c = await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisionResult = const DecisionPaired('ws-1', 'Parity Motors');
    await checkStatus(tester);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Continue to App Lock'));
    await tester.pumpAndSettle();
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
    expect(c.isOwner, isTrue);
    final s = sessions.session!;
    expect((s.ws, s.showroom, s.phoneName), ('ws-1', 'Parity Motors', 'SM-A175F'));
  });

  testWidgets('the session is saved before Approved is shown', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisionResult = const DecisionPaired('ws-1', 'Parity Motors');
    var savedWhenShown = false;
    pc.onMember = () => savedWhenShown = sessions.session != null;
    await checkStatus(tester);
    expect(savedWhenShown, isFalse, reason: 'not before the member doc is read');
    expect(find.text('Approved'), findsOneWidget);
    expect(sessions.session?.ws, 'ws-1');
    expect(sessions.pendingPairing, isNull);
  });

  testWidgets('denied shows "Declined on Windows PC" without a date', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisionResult = const DecisionDenied();
    await checkStatus(tester);
    expect(find.text('Declined on Windows PC'), findsOneWidget);
    expect(find.textContaining('Dec 2026'), findsNothing);
    expect(sessions.pendingPairing, isNull);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Enter New Pairing Code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter Pairing Code'), findsWidgets);
    expect(find.widgetWithText(TextField, '123456'), findsNothing, reason: 'fields cleared');
  });

  testWidgets('closed shows the closed message', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisionResult = const DecisionClosed();
    pc.memberResult = const MemberMissing();
    await checkStatus(tester);
    expect(find.text('The PC closed pairing without a decision. Make a new code on the PC.'), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Enter New Pairing Code'), findsOneWidget);
    expect(sessions.pendingPairing, isNull);
  });

  testWidgets('polling slows to 10 s after 2 minutes and stops when 09 is left', (tester) async {
    await open(tester, SpRoutes.pairing);
    await typeAndVerify(tester, '123456');
    pc.decisions = 0;
    await tester.pump(const Duration(minutes: 2));
    expect(pc.decisions, 40, reason: 'every 3 s for 2 minutes');
    pc.decisions = 0;
    await tester.pump(const Duration(seconds: 60));
    expect(pc.decisions, 6, reason: 'every 10 s after that');
    tester.state<NavigatorState>(find.byType(Navigator).first).pushReplacementNamed(SpRoutes.welcome);
    await tester.pumpAndSettle();
    expect(find.text('Device Access'), findsNothing);
    pc.decisions = 0;
    await tester.pump(const Duration(minutes: 1));
    expect(pc.decisions, 0);
  });

  testWidgets('QR scan fills the code', (tester) async {
    await open(tester, SpRoutes.pairing,
        c: controller(qr: const SampleQrScanner(QrRead('showroompulse://pair?code=654321'))));
    await tester.tap(find.text('Scan QR'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Camera'));
    await tester.pump();
    await tester.pump();
    expect(find.widgetWithText(TextField, '654321'), findsOneWidget);
  });

  testWidgets('camera denied falls back to typing', (tester) async {
    await open(tester, SpRoutes.pairing, c: controller(qr: const SampleQrScanner(QrCameraDenied())));
    await tester.tap(find.text('Scan QR'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Camera'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Camera not allowed. Type the 6 digits instead.'), findsOneWidget);
    expect(find.text('Six-digit pairing code'), findsOneWidget, reason: 'the Type code tab');
  });

  testWidgets('a foreign QR is refused', (tester) async {
    await open(tester, SpRoutes.pairing,
        c: controller(qr: const SampleQrScanner(QrRead('https://example.com/pair?code=654321'))));
    await tester.tap(find.text('Scan QR'));
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Camera'));
    await tester.pump();
    await tester.pump();
    expect(find.text('This is not a Showroom Pulse pairing code.'), findsOneWidget);
    expect(find.widgetWithText(TextField, '654321'), findsNothing);
  });

  testWidgets('pendingPairing is saved before ask and gets ws and showroom after it', (tester) async {
    await open(tester, SpRoutes.pairing);
    PendingPairing? beforeAsk;
    pc.onAsk = () => beforeAsk = sessions.pendingPairing;
    await typeAndVerify(tester, '123456');
    expect((beforeAsk?.code, beforeAsk?.phoneName, beforeAsk?.ws), ('123456', 'SM-A175F', null));
    final after = sessions.pendingPairing!;
    expect((after.code, after.ws, after.showroom), ('123456', 'ws-1', 'Parity Motors'));
  });

  testWidgets('app killed after Allow: the next start finds the active member and opens App Lock setup',
      (tester) async {
    await sessions.setPendingPairing(PendingPairing(
        code: '123456', phoneName: 'SM-A175F', askedAt: DateTime(2026, 12, 10, 10), ws: 'ws-1', showroom: 'Parity Motors'));
    pc.decisionResult = const DecisionClosed(); // the PC has since cleaned up the code
    final c = await open(tester, SpRoutes.splash);
    await tester.pumpAndSettle();
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
    expect(sessions.session?.ws, 'ws-1');
    expect(sessions.pendingPairing, isNull);
    expect(c.isOwner, isTrue);
  });

  testWidgets('app killed while waiting: the next start resumes polling', (tester) async {
    await sessions.setPendingPairing(PendingPairing(
        code: '123456', phoneName: 'SM-A175F', askedAt: DateTime(2026, 12, 10, 10), ws: 'ws-1', showroom: 'Parity Motors'));
    pc.memberResult = const MemberMissing();
    await open(tester, SpRoutes.splash);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Pending approval'), findsOneWidget);
    expect(find.text('SM-A175F'), findsOneWidget);
    expect(find.text('Parity Motors'), findsOneWidget);
    pc.decisions = 0;
    await tester.pump(const Duration(seconds: 9));
    expect(pc.decisions, 3);
  });

  testWidgets('a removed phone shows Removed on the PC at start', (tester) async {
    await sessions.setPendingPairing(PendingPairing(
        code: '123456', phoneName: 'SM-A175F', askedAt: DateTime(2026, 12, 10, 10), ws: 'ws-1', showroom: 'Parity Motors'));
    pc.memberResult = const MemberRevoked();
    await open(tester, SpRoutes.splash);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(find.text('Removed on the PC'), findsOneWidget);
  });
}

class _FakePc implements PairingClient {
  PairingAsk askResult = const AskSent('ws-1', 'Parity Motors');
  PairingDecision decisionResult = const DecisionWaiting();
  MemberState memberResult = MemberActive(DateTime(2026, 12, 10, 10, 30));
  final asked = <String>[];
  int decisions = 0;
  void Function()? onAsk;
  void Function()? onMember;

  @override
  Future<PairingAsk> ask(String code, String phoneName) async {
    onAsk?.call();
    asked.add('$code/$phoneName');
    return askResult;
  }

  @override
  Future<PairingDecision> decision(String code) async {
    decisions++;
    return decisionResult;
  }

  @override
  Future<MemberState> member(String ws) async {
    onMember?.call();
    return memberResult;
  }

  @override
  Future<bool> removeSelf(String ws) async => true;
}
// Authored by: Moazzam Samoo
