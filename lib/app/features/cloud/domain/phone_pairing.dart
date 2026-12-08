import 'dart:math';

/// The one-time code a phone uses to join (Screen 4, plan §4.6, W3). The
/// PC shows it as a QR and as 6 digits together; the QR holds only the code.
abstract final class PairingCode {
  static const life = Duration(minutes: 10);
  static const _scheme = 'showroompulse://pair?code=';

  static String next([Random? random]) {
    final r = random ?? Random.secure();
    return List.generate(6, (_) => r.nextInt(10)).join();
  }

  static String qrText(String code) => '$_scheme$code';

  /// The code in a scanned QR, or null when it is not ours.
  static String? fromQr(String text) {
    if (!text.startsWith(_scheme)) return null;
    final code = text.substring(_scheme.length);
    return RegExp(r'^\d{6}$').hasMatch(code) ? code : null;
  }
}

enum PairingStatus { waiting, requested, paired, denied }

/// `pairings/<code>`: made by the PC, a phone asks on it, the PC decides.
class PairingState {
  const PairingState({required this.status, this.phoneUid = '', this.phoneName = '', this.phoneId = ''});

  final PairingStatus status;
  final String phoneUid;
  final String phoneName;

  /// The phone's hashed id ('' from an older phone app).
  final String phoneId;

  static PairingState fromDoc(Map<String, Object?> d) => PairingState(
        status: PairingStatus.values.where((s) => s.name == d['status']).firstOrNull ?? PairingStatus.waiting,
        phoneUid: d['phoneUid'] is String ? d['phoneUid'] as String : '',
        phoneName: d['phoneName'] is String ? d['phoneName'] as String : '',
        phoneId: d['phoneId'] is String ? d['phoneId'] as String : '',
      );
}

/// `workspaces/<ws>/members/<uid>`: a phone the owner allowed.
class PairedPhone {
  const PairedPhone({required this.uid, required this.name, required this.active, this.pairedAt, this.phoneId = ''});

  final String uid;
  final String name;
  final bool active;
  final DateTime? pairedAt;

  /// The phone's hashed id; the same phone after an uninstall has the same one.
  final String phoneId;

  static PairedPhone fromDoc(String uid, Map<String, Object?> d) => PairedPhone(
        uid: uid,
        name: d['name'] is String && (d['name'] as String).isNotEmpty ? d['name'] as String : 'Phone',
        active: d['status'] == 'active',
        pairedAt: d['pairedAt'] is DateTime ? d['pairedAt'] as DateTime : null,
        phoneId: d['phoneId'] is String ? d['phoneId'] as String : '',
      );
}

/// Pairing and the paired phones, as the signed-in owner (REST in the app).
abstract interface class PairingStore {
  /// False when the code is in use by another showroom (pick another).
  Future<bool> create(String code, {required String workspace, required String showroom});

  /// Null when the pairing is gone.
  Future<PairingState?> read(String code);

  /// Adds the phone, and in the same commit revokes [replaces]: this
  /// phone's own older entries (same [phoneId], after an uninstall).
  Future<void> allow(String code,
      {required String workspace,
      required String phoneUid,
      required String phoneName,
      String phoneId = '',
      List<String> replaces = const []});
  Future<void> deny(String code);
  Future<void> remove(String code);
  Future<List<PairedPhone>> phones(String workspace);
  Future<void> revoke(String workspace, String phoneUid);
}
// Authored by: Moazzam Samoo
