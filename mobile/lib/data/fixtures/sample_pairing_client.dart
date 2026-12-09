import '../cloud/pairing_client.dart';

/// Pairing without Firebase, for previews and widget tests.
///
/// 482910 is allowed by the PC, 444555 is denied, 111222 and 222333 are used
/// or expired; any other code is unknown.
class SamplePairingClient implements PairingClient {
  SamplePairingClient({bool Function()? isOffline}) : _offline = isOffline ?? (() => false);

  final bool Function() _offline;
  static const ws = 'ws-sample';
  static const showroom = 'Sample Motors · Saddar';
  static final pairedAt = DateTime(2026, 12, 10, 16, 12);

  @override
  Future<PairingAsk> ask(String code, String phoneName) async {
    if (_offline()) return const AskOffline();
    return switch (code.trim()) {
      '482910' || '444555' => const AskSent(ws, showroom),
      '111222' || '222333' => const AskUsedOrExpired(),
      _ => const AskUnknownCode(),
    };
  }

  @override
  Future<PairingDecision> decision(String code) async {
    if (_offline()) return const DecisionOffline();
    return switch (code) {
      '482910' => const DecisionPaired(ws, showroom),
      '444555' => const DecisionDenied(),
      _ => const DecisionClosed(),
    };
  }

  @override
  Future<MemberState> member(String ws) async =>
      _offline() ? const MemberOffline() : MemberActive(pairedAt);

  @override
  Future<bool> removeSelf(String ws) async => !_offline();
}
// Authored by: Moazzam Samoo
