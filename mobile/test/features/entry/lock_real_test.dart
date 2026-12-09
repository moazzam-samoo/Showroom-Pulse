import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_ledger_builder.dart';
import 'package:showroom_pulse_mobile/data/cloud/pairing_client.dart';
import 'package:showroom_pulse_mobile/data/cloud/record_mapper.dart';
import 'package:showroom_pulse_mobile/data/local_wipe.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/entry/app_lock_setup_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/settings/settings_screen.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

import '../../data/record_samples.dart';

/// 01 Splash, 10 App Lock and 08 Choose Showroom on the real PIN, session
/// and wipe (plan Task 3).
void main() {
  const session = SavedSession(ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'SM-A175F');
  final seen = DateTime(2026, 12, 10, 15, 40);
  final dataset = RecordMapper.toDataset([RecordSamples.settings()],
      workspace: 'ws-1', heartbeat: Heartbeat(pcSeenAt: seen), clock: AppClock.fixture);

  late SessionStore sessions;
  late PinStore pin;
  late _FakePc pc;
  late _FakeSource source;
  late List<String> calls;
  late Duration uptime;

  setUp(() {
    sessions = SessionStore.memory();
    pin = PinStore.memory();
    pc = _FakePc();
    source = _FakeSource(dataset);
    calls = [];
    uptime = Duration.zero;
  });

  MockAppController controller({bool deleteFails = false, void Function()? onClearCache}) => MockAppController(
        pairing: pc,
        sessions: sessions,
        pin: pin,
        ownerSourceFor: (s) => source,
        deleteLogin: () async {
          calls.add('deleteLogin');
          if (deleteFails) throw StateError('requires-recent-login');
        },
        signOutLogin: () async => calls.add('signOut'),
        clearCache: () async {
          onClearCache?.call();
          calls.add('clearCache');
        },
        uptime: () => uptime,
      );

  Future<MockAppController> start(WidgetTester tester, {MockAppController? c}) async {
    final app = c ?? controller();
    await tester.pumpWidget(ShowroomPulseApp(key: UniqueKey(), controller: app, splashDelay: Duration.zero));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> paired({bool withPin = true}) async {
    await sessions.setSession(session);
    if (withPin) await pin.save('4821');
  }

  Future<void> typePin(WidgetTester tester, String digits) async {
    for (final d in digits.split('')) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.pump();
    await tester.pump();
  }

  testWidgets('no session opens Welcome', (tester) async {
    await start(tester);
    expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
  });

  testWidgets('a saved session with PIN opens the lock', (tester) async {
    await paired();
    await start(tester);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
  });

  testWidgets('a saved session without PIN opens App Lock setup', (tester) async {
    await paired(withPin: false);
    await start(tester);
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
  });

  testWidgets('lock shows the saved showroom name', (tester) async {
    await paired();
    await start(tester);
    expect(find.text('Parity Motors · Main branch'), findsOneWidget);
  });

  testWidgets('right PIN opens Home with the cached data', (tester) async {
    await paired();
    final c = await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    expect(c.isLocked, isFalse);
    expect(c.currentWorkspace.showroomName, 'Parity Motors');
    expect(find.text('Unlock Showroom Pulse'), findsNothing);
  });

  testWidgets('wrong PIN shows the error and keeps the lock', (tester) async {
    await paired();
    final c = await start(tester);
    await typePin(tester, '1111');
    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);
    expect(c.isLocked, isTrue);
  });

  testWidgets('5 wrong PINs wait 30 seconds', (tester) async {
    await paired();
    final c = await start(tester);
    for (var i = 0; i < 5; i++) {
      await typePin(tester, '1111');
    }
    expect(find.text('Too many tries. Try again in 30 s.'), findsOneWidget);
    await typePin(tester, '4821');
    expect(c.isLocked, isTrue, reason: 'the keypad waits');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Too many tries. Try again in 29 s.'), findsOneWidget, reason: 'the countdown goes down');
    await tester.pump(const Duration(seconds: 28));
    expect(find.text('Too many tries. Try again in 1 s.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Too many tries'), findsNothing);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    expect(c.isLocked, isFalse);
  });

  testWidgets('resume after 60 s locks, after 10 s does not', (tester) async {
    await paired();
    final c = await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    c.handleAppPaused();
    uptime += const Duration(seconds: 10);
    c.handleAppResumed();
    expect(c.isLocked, isFalse);
    c.handleAppPaused();
    uptime += const Duration(seconds: 61);
    c.handleAppResumed();
    expect(c.isLocked, isTrue);
  });

  group('Forgot PIN (M8)', () {
    Future<void> forgot(WidgetTester tester) async {
      await tester.tap(find.text('Forgot PIN? Pair this phone again'));
      await tester.pumpAndSettle();
      expect(find.text('This phone will be removed from your showroom. Pair it again from the PC.'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Remove and pair again'));
      await tester.pump();
      await tester.pumpAndSettle();
    }

    testWidgets('Forgot PIN releases the slot, deletes the login and wipes', (tester) async {
      await paired();
      await start(tester);
      await forgot(tester);
      expect(pc.removed, ['ws-1']);
      expect(calls, containsAllInOrder(['clearCache', 'deleteLogin']));
      expect(await pin.isSet, isFalse);
      expect(sessions.session, isNull);
      expect(sessions.pendingRelease, isNull);
      expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
    });

    testWidgets('Settings Sign Out releases the slot like Forgot PIN and returns to Welcome', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(390, 884);
      addTearDown(tester.view.reset);
      await paired();
      await start(tester);
      await typePin(tester, '4821');
      await tester.pumpAndSettle();
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Settings'), 120,
          scrollable: find.descendant(of: find.byType(MoreScreen), matching: find.byType(Scrollable)));
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Sign Out'), 200,
          scrollable: find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first);
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('This phone will be removed from your showroom. Pair it again from the PC.'), findsOneWidget);
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Out'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(pc.removed, ['ws-1']);
      expect(calls, containsAllInOrder(['clearCache', 'deleteLogin']));
      expect(await pin.isSet, isFalse);
      expect((sessions.session, sessions.pendingRelease), (null, null));
      expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
    });

    testWidgets('08 with no copy: Enter Pairing Code releases this phone first (no second slot)', (tester) async {
      await paired();
      source
        ..cache = null
        ..next = const Offline(null);
      await start(tester);
      await typePin(tester, '4821');
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Enter Pairing Code'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(pc.removed, ['ws-1']);
      expect(sessions.session, isNull);
      expect(find.text('Scan QR'), findsWidgets, reason: 'on 03 Enter Pairing Code');
    });

    testWidgets('pendingRelease is saved before the wipe', (tester) async {
      await paired();
      String? releaseAtWipe;
      await start(tester, c: controller(onClearCache: () => releaseAtWipe = sessions.pendingRelease));
      await forgot(tester);
      expect(releaseAtWipe, 'ws-1');
    });

    testWidgets('Forgot PIN offline wipes now and releases at the next online start', (tester) async {
      await paired();
      pc.online = false;
      await start(tester);
      await forgot(tester);
      expect(sessions.session, isNull, reason: 'wiped at once');
      expect(await pin.isSet, isFalse);
      expect(sessions.pendingRelease, 'ws-1');
      expect(calls, isNot(contains('deleteLogin')), reason: 'the login is kept to release later');
      expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);

      pc.online = true;
      await start(tester, c: controller());
      expect(pc.removed, ['ws-1']);
      expect(calls, contains('deleteLogin'));
      expect(sessions.pendingRelease, isNull);
      expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
    });

    testWidgets('app killed between the wipe and the release: the next start finishes the release', (tester) async {
      await sessions.setPendingRelease('ws-1'); // the wipe already ran
      await start(tester);
      expect(pc.removed, ['ws-1']);
      expect(calls, contains('deleteLogin'));
      expect(sessions.pendingRelease, isNull);
      expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
    });

    testWidgets('release finishes when the PC already revoked the phone or the member is missing', (tester) async {
      // removeSelf says done for both (refused / not found); see pairing_client_test.
      await sessions.setPendingRelease('ws-1');
      pc.alreadyGone = true;
      await start(tester);
      expect(sessions.pendingRelease, isNull);
      expect(calls, contains('deleteLogin'));
    });

    testWidgets('delete login failing falls back to sign out and still clears pendingRelease', (tester) async {
      await sessions.setPendingRelease('ws-1');
      await start(tester, c: controller(deleteFails: true));
      expect(calls, containsAllInOrder(['deleteLogin', 'signOut']));
      expect(sessions.pendingRelease, isNull);
    });
  });

  testWidgets('revoked member at start wipes and shows 09 Removed on the PC', (tester) async {
    await paired();
    pc.memberState = const MemberRevoked();
    await start(tester);
    expect(find.text('Removed on the PC'), findsOneWidget);
    expect(sessions.session, isNull);
    expect(await pin.isSet, isFalse);
    expect(calls, contains('clearCache'));
  });

  testWidgets('missing member at start wipes and says the online copy was deleted', (tester) async {
    await paired();
    pc.memberState = const MemberMissing();
    await start(tester);
    expect(find.text("This showroom's online copy was deleted. Your PC still has all its data."), findsOneWidget);
    expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
    expect(sessions.session, isNull);
  });

  testWidgets('revoke while a contract detail and a PDF preview are open: both close, data wiped, 09 shown',
      (tester) async {
    await paired();
    final c = await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('Contract detail'))));
    await tester.pumpAndSettle();
    nav.push(MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('PDF preview'))));
    await tester.pumpAndSettle();

    source.next = const Revoked();
    await c.refreshOwner();
    await tester.pumpAndSettle();
    expect(find.text('Contract detail'), findsNothing);
    expect(find.text('PDF preview'), findsNothing);
    expect(find.text('Removed on the PC'), findsOneWidget);
    expect(sessions.session, isNull);
    expect(c.currentWorkspace.showroomName, isNot('Parity Motors'));
  });

  testWidgets('a refresh running during the wipe does not write the cache back', (tester) async {
    await paired();
    final c = await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    final slow = Completer<WorkspaceLoad>();
    source.pending = slow;
    final refresh = c.refreshOwner();
    await LocalWipe.all(end: WipeEnd.signedOut);
    slow.complete(Loaded(dataset, Heartbeat(pcSeenAt: seen), null));
    await refresh;
    await tester.pumpAndSettle();
    expect(c.isOwner, isFalse);
    expect(c.currentWorkspace.showroomName, isNot('Parity Motors'));
  });

  testWidgets('offline start with cache opens with cached data', (tester) async {
    await paired();
    pc.memberState = const MemberOffline();
    final c = await start(tester);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    expect(c.currentWorkspace.showroomName, 'Parity Motors');
  });

  testWidgets('offline first start without cache shows the no-snapshot state', (tester) async {
    await paired();
    pc.memberState = const MemberOffline();
    source.cache = null;
    source.next = const Offline(null);
    await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    expect(find.text('Offline: No saved data'), findsOneWidget);
    expect(find.textContaining('Parity Motors'), findsWidgets);
  });

  testWidgets('first pull done: 08 shows the showroom card and opens it', (tester) async {
    await paired();
    source.cache = null;
    source.next = Loaded(dataset, Heartbeat(pcSeenAt: seen), null);
    final c = await start(tester);
    await typePin(tester, '4821');
    await tester.pumpAndSettle();
    expect(find.text('Main branch · Owner'), findsOneWidget);
    expect(find.text('Synced · 10 Dec, 3:40 pm'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Open Parity Motors'));
    await tester.pumpAndSettle();
    expect(c.currentWorkspace.showroomName, 'Parity Motors');
    expect(find.text('Choose Showroom'), findsNothing);
  });

  testWidgets('the PIN is optional: Skip opens Home, and the next start opens Home with no lock', (tester) async {
    await paired(withPin: false);
    final c = await start(tester);
    expect(find.textContaining('Fingerprint'), findsNothing);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect((c.isOwner, c.isLocked, c.isPinConfigured), (true, false, false));
    expect(find.text('Unlock Showroom Pulse'), findsNothing);
    expect(find.byType(AppLockSetupScreen), findsNothing);

    final again = await start(tester, c: controller());
    expect((again.isOwner, again.isLocked), (true, false));
    expect(find.text('Unlock Showroom Pulse'), findsNothing);
    again.handleAppPaused();
    uptime += const Duration(minutes: 5);
    again.handleAppResumed();
    expect(again.isLocked, isFalse, reason: 'no PIN: nothing to lock with');
  });

  testWidgets('the first setup offers Skip', (tester) async {
    await tester.pumpWidget(ShowroomPulseApp(
        key: UniqueKey(), controller: controller()..startOwnerSession(), initialRoute: SpRoutes.appLockSetup));
    await tester.pumpAndSettle();
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('setting the PIN saves a hash and asks for it next start', (tester) async {
    await paired(withPin: false);
    await start(tester);
    await typePin(tester, '4821');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
    await tester.pump();
    await typePin(tester, '4821');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Enable App Lock'));
    await tester.pumpAndSettle();
    expect(await pin.verify('4821'), isTrue);
    await start(tester, c: controller());
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
  });

  testWidgets('Firebase not started with a saved session: Startup check failed, nothing wiped', (tester) async {
    await paired();
    final c = MockAppController(firebaseReady: false, sessions: sessions, pin: pin, ownerSourceFor: (s) => source);
    await start(tester, c: c);
    expect(find.text('Unable to verify access'), findsOneWidget);
    expect(find.text('Startup check failed'), findsOneWidget);
    expect(sessions.session, isNotNull);
    expect(await pin.isSet, isTrue);
  });

  test('pairing status of a removed phone is revoked', () {
    expect(PairingStatus.revoked.name, 'revoked');
  });
}

class _FakePc implements PairingClient {
  bool online = true;
  bool alreadyGone = false;
  MemberState memberState = MemberActive(DateTime(2026, 12, 10, 10, 30));
  final removed = <String>[];

  @override
  Future<PairingAsk> ask(String code, String phoneName) async => const AskOffline();
  @override
  Future<PairingDecision> decision(String code) async => const DecisionOffline();
  @override
  Future<MemberState> member(String ws) async => memberState;
  @override
  Future<bool> removeSelf(String ws) async {
    if (!online) return false;
    removed.add(ws);
    return true;
  }
}

class _FakeSource implements WorkspaceSource {
  _FakeSource(this.cache);
  WorkspaceDataset? cache;
  WorkspaceLoad? next;
  Completer<WorkspaceLoad>? pending;

  @override
  Future<WorkspaceDataset?> cached() async => cache;

  @override
  Future<WorkspaceLoad> refresh() async {
    final p = pending;
    if (p != null) {
      pending = null;
      return p.future;
    }
    final n = next ?? Loaded(cache!, const Heartbeat(), null);
    if (n is Loaded) cache = n.dataset;
    return n;
  }

  @override
  Future<bool> hasNews() async => false;
}
// Authored by: Moazzam Samoo
