import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_pulse_mobile/data/session_store.dart';

/// What must survive an app kill: a pairing asked for, a slot still to
/// release, the saved session.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('pending pairing, pending release and session survive a restart', () async {
    final store = await SessionStore.open();
    await store.setPendingPairing(
        PendingPairing(code: '123456', phoneName: 'SM-A175F', askedAt: DateTime(2026, 12, 10, 9)));
    await store.setPendingRelease('ws-old');
    await store.setSession(const SavedSession(ws: 'ws-1', showroom: 'Parity Motors', phoneName: 'SM-A175F'));

    final again = await SessionStore.open();
    expect(again.pendingPairing!.code, '123456');
    expect(again.pendingPairing!.phoneName, 'SM-A175F');
    expect(again.pendingPairing!.askedAt, DateTime(2026, 12, 10, 9));
    expect(again.pendingRelease, 'ws-old');
    expect(again.session!.ws, 'ws-1');
    expect(again.session!.showroom, 'Parity Motors');
  });

  test('the wipe clears everything except the slot still to release', () async {
    final store = await SessionStore.open();
    await store.setPendingPairing(PendingPairing(code: '1', phoneName: 'p', askedAt: DateTime(2026)));
    await store.setPendingRelease('ws-1');
    await store.setSession(const SavedSession(ws: 'ws-1', showroom: 's', phoneName: 'p'));

    await store.clearForWipe();

    final again = await SessionStore.open();
    expect(again.pendingPairing, isNull);
    expect(again.session, isNull);
    expect(again.pendingRelease, 'ws-1');
    await again.setPendingRelease(null);
    expect((await SessionStore.open()).pendingRelease, isNull);
  });

  test('damaged saved values read as nothing', () async {
    SharedPreferences.setMockInitialValues({'session.pendingPairing': '{bad', 'session.saved': '[]'});
    final store = await SessionStore.open();
    expect(store.pendingPairing, isNull);
    expect(store.session, isNull);
  });
}
// Authored by: Moazzam Samoo
