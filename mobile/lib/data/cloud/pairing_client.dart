import 'package:showroom_firestore/showroom_firestore.dart';
import 'package:showroom_sync/showroom_sync.dart';

import '../app_clock.dart';

/// The phone's Firebase login as pairing needs it ([CloudSession] in the app).
abstract interface class PhoneLogin {
  /// Signs in anonymously if needed; returns the uid.
  Future<String> ensureSignedIn();

  /// The saved login once Firebase has loaded it (it may come a moment after
  /// start); null when there is none. Never makes a new one.
  Future<String?> restore();

  /// Drops the current login and signs in anonymously again: a new uid.
  Future<String> signInFresh();
  String? get uid;
}

/// What came of asking on a code.
sealed class PairingAsk {
  const PairingAsk();
}

/// The PC got the request; it shows the phone's name with Allow / Deny.
class AskSent extends PairingAsk {
  const AskSent(this.ws, this.showroom);
  final String ws;
  final String showroom;
}

/// No such code (or not six digits).
class AskUnknownCode extends PairingAsk {
  const AskUnknownCode();
}

/// The code exists but cannot be asked on: already used, or older than 10 minutes.
class AskUsedOrExpired extends PairingAsk {
  const AskUsedOrExpired();
}

class AskOffline extends PairingAsk {
  const AskOffline();
}

/// The server answered with an error (busy, 5xx): try again.
class AskFailed extends PairingAsk {
  const AskFailed(this.message);
  final String message;
}

/// The PC's answer, read from the code.
sealed class PairingDecision {
  const PairingDecision();
}

class DecisionWaiting extends PairingDecision {
  const DecisionWaiting();
}

class DecisionPaired extends PairingDecision {
  const DecisionPaired(this.ws, this.showroom);
  final String ws;
  final String showroom;
}

class DecisionDenied extends PairingDecision {
  const DecisionDenied();
}

/// The code is gone: the PC closed pairing without a decision.
class DecisionClosed extends PairingDecision {
  const DecisionClosed();
}

class DecisionOffline extends PairingDecision {
  const DecisionOffline();
}

/// This phone's member doc on the showroom.
sealed class MemberState {
  const MemberState();
}

class MemberActive extends MemberState {
  const MemberActive(this.pairedAt);

  /// Pakistan time; null if the PC wrote none.
  final DateTime? pairedAt;
}

class MemberRevoked extends MemberState {
  const MemberRevoked();
}

class MemberMissing extends MemberState {
  const MemberMissing();
}

class MemberOffline extends MemberState {
  const MemberOffline();
}

/// Pairing with the owner's PC (plan Task 2). The PC makes `pairings/<code>`;
/// the phone asks on it once; the PC writes Allow or Deny.
abstract interface class PairingClient {
  Future<PairingAsk> ask(String code, String phoneName);
  Future<PairingDecision> decision(String code);
  Future<MemberState> member(String ws);

  /// M8: this phone marks its own member doc revoked, freeing its slot on
  /// the PC. True when done, also when it was already revoked or is gone;
  /// false when offline (try again later).
  Future<bool> removeSelf(String ws);
}

/// The text a pairing QR holds: `showroompulse://pair?code=<6 digits>`.
abstract final class PairingQr {
  static final _code = RegExp(r'^[0-9]{6}$');

  /// The code in [payload], or null when it is not a Showroom Pulse pairing QR.
  static String? codeOf(String payload) {
    final uri = Uri.tryParse(payload.trim());
    if (uri == null || uri.scheme != 'showroompulse' || uri.host != 'pair') return null;
    final code = uri.queryParameters['code'];
    return code != null && _code.hasMatch(code) ? code : null;
  }

  static bool isCode(String code) => _code.hasMatch(code);
}

/// Firebase did not start: pairing cannot reach the PC.
class UnavailablePairingClient implements PairingClient {
  const UnavailablePairingClient();
  static const message = 'Unable to verify access. Close the app and open it again.';
  @override
  Future<PairingAsk> ask(String code, String phoneName) async => const AskFailed(message);
  @override
  Future<PairingDecision> decision(String code) async => const DecisionOffline();
  @override
  Future<MemberState> member(String ws) async => const MemberOffline();
  @override
  Future<bool> removeSelf(String ws) async => false;
}

/// [PairingClient] over Firestore REST as the phone's anonymous login.
class FirestorePairingClient implements PairingClient {
  FirestorePairingClient(this._docs, {required PhoneLogin login, Future<String?> Function()? phoneId})
      : _login = login,
        _phoneId = phoneId;

  final FirestoreDocs _docs;
  final PhoneLogin _login;

  /// This phone's hashed id (`PhoneId.read`); the PC replaces an older
  /// entry with the same id when it allows this one.
  final Future<String?> Function()? _phoneId;

  @override
  Future<PairingAsk> ask(String code, String phoneName) async {
    if (!PairingQr.isCode(code)) return const AskUnknownCode();
    final path = 'pairings/$code';
    try {
      // Each new pairing is a new phone login: the PC cannot add a uid it
      // once revoked again (its member doc stays, ALREADY_EXISTS).
      final uid = await _login.signInFresh();
      // The rules let anyone read a code that does not exist (a 404), but not
      // someone else's code: a refusal here means the code is there.
      try {
        if (await _docs.get(path) == null) return const AskUnknownCode();
      } on PermissionDeniedException {
        // exists, not ours yet
      }
      try {
        final phoneId = await _phoneId?.call();
        await _docs.update(
            path,
            {
              'status': 'requested',
              'phoneUid': uid,
              'phoneName': phoneName,
              if (phoneId != null && phoneId.isNotEmpty) 'phoneId': phoneId,
            },
            serverTime: ['requestedAt']);
      } on PermissionDeniedException {
        return const AskUsedOrExpired();
      } on FirestoreException catch (e) {
        // The code went between the read and the write.
        if (e.status == 404) return const AskUnknownCode();
        rethrow;
      }
      final doc = await _docs.get(path);
      return AskSent('${doc?.data['ws'] ?? ''}', '${doc?.data['showroom'] ?? ''}');
    } on SyncNetworkException catch (e) {
      return e.status == null ? const AskOffline() : AskFailed(e.message);
    } on PermissionDeniedException catch (e) {
      return AskFailed('$e');
    } catch (e) {
      return AskFailed('$e'); // a refused sign-in, say
    }
  }

  @override
  Future<PairingDecision> decision(String code) async {
    try {
      final doc = await _docs.get('pairings/$code');
      if (doc == null) return const DecisionClosed();
      return switch (doc.data['status']) {
        'paired' => DecisionPaired('${doc.data['ws'] ?? ''}', '${doc.data['showroom'] ?? ''}'),
        'denied' => const DecisionDenied(),
        _ => const DecisionWaiting(),
      };
    } on SyncNetworkException {
      return const DecisionOffline();
    } on PermissionDeniedException {
      // Not ours any more (another phone asked first): treat as closed.
      return const DecisionClosed();
    }
  }

  @override
  Future<MemberState> member(String ws) async {
    try {
      // A new login would not be the member: never make one here.
      final uid = _login.uid ?? await _login.restore();
      if (uid == null) return const MemberMissing();
      final doc = await _docs.get('workspaces/$ws/members/$uid');
      if (doc == null) return const MemberMissing();
      if (doc.data['status'] == 'revoked') return const MemberRevoked();
      return MemberActive(BusinessTime.parse(doc.data['pairedAt']));
    } on SyncNetworkException {
      return const MemberOffline();
    } on PermissionDeniedException {
      // A deleted workspace or a removed member: the rules refuse the read.
      return const MemberMissing();
    }
  }

  @override
  Future<bool> removeSelf(String ws) async {
    final uid = _login.uid ?? await _login.restore();
    if (uid == null) return true; // no login: no member of ours to release
    try {
      await _docs.update('workspaces/$ws/members/$uid', {'status': 'revoked', 'revokedBy': 'phone'},
          serverTime: ['revokedAt']);
      return true;
    } on PermissionDeniedException {
      return true; // already revoked by the PC, or the online copy is gone
    } on FirestoreException catch (e) {
      if (e.status == 404) return true;
      rethrow;
    } on SyncNetworkException {
      return false;
    }
  }
}
// Authored by: Moazzam Samoo
