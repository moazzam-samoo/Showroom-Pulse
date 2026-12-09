import 'license_admin.dart';
import 'subscription_repository.dart' show pakistanDate;

/// What a payment was for.
enum PaymentSource {
  /// An offline license (new, renewal, extension, Lifetime).
  license,

  /// A Cloud plan.
  cloud,
}

/// One payment in the ledger (LM03), read from a `billing_log` line.
class LedgerEntry {
  const LedgerEntry({
    required this.id,
    required this.at,
    required this.source,
    required this.kind,
    required this.showroom,
    required this.target,
    required this.amountPkr,
    this.method = '',
    this.tid = '',
    this.pcId = '',
    this.recordedBy = '',
    this.detail = '',
    this.seq = 0,
  });

  final String id;
  final DateTime at;
  final PaymentSource source;

  /// new, renewal, extend, lifetime (licenses) or the Cloud plan name.
  final String kind;
  final String showroom;

  /// The showroom id (licenses) or the workspace id (Cloud).
  final String target;
  final int amountPkr;
  final String method;
  final String tid;
  final String pcId;

  /// Where it was recorded: a website request, the License Manager by hand,
  /// a Cloud payment proof or Approve.
  final String recordedBy;
  final String detail;

  /// Orders lines written in the same instant.
  final int seq;

  /// The Pakistan month, `2026-12`.
  String get month {
    final d = pakistanDate(at);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  String get kindLabel => switch (kind) {
        'new' => 'New license',
        'renewal' => 'Renewal',
        'extend' => 'Extension',
        'lifetime' => 'Lifetime',
        _ => source == PaymentSource.cloud ? 'Cloud · $kind' : kind,
      };

  String get methodLabel => switch (method.toLowerCase()) {
        'jazzcash' => 'JazzCash',
        'easypaisa' => 'EasyPaisa',
        'bank' => 'Bank',
        'cash' => 'Cash',
        _ => method,
      };

  static final _amount = RegExp(r'Rs ([\d,]+)');
  static final _plan = RegExp(r':\s*(.+?), Rs');

  /// The payment in a `billing_log` line, or null when the line is not a
  /// payment (plan edits, trials, deletes...). Cloud lines written before
  /// the structured fields are read from their text.
  static LedgerEntry? fromLog(String id, Map<String, Object?> d) {
    final action = d['action'] as String? ?? '';
    final at = d['at'] as DateTime? ?? DateTime.utc(2000);
    final target = d['target'] as String? ?? '';
    final detail = d['detail'] as String? ?? '';
    int amountOf() {
      final a = d['amountPkr'];
      if (a is int) return a;
      final m = _amount.firstMatch(detail);
      return m == null ? 0 : int.parse(m.group(1)!.replaceAll(',', ''));
    }

    String showroomOf() =>
        d['showroom'] as String? ?? (detail.contains(':') ? detail.substring(0, detail.indexOf(':')).trim() : '');

    switch (action) {
      case 'license_paid':
        final amount = amountOf();
        if (amount <= 0) return null;
        return LedgerEntry(
          id: id,
          at: at,
          source: PaymentSource.license,
          kind: d['kind'] as String? ?? 'renewal',
          showroom: showroomOf(),
          target: target,
          amountPkr: amount,
          method: d['method'] as String? ?? '',
          tid: d['tid'] as String? ?? '',
          pcId: d['pcId'] as String? ?? '',
          recordedBy: d['requestId'] != null ? 'Website request' : 'License Manager',
          detail: detail,
          seq: d['seq'] as int? ?? 0,
        );
      case 'paid' || 'paid plan started':
        final amount = amountOf();
        if (amount <= 0) return null;
        final plan = d['plan'] as String? ?? _plan.firstMatch(detail)?.group(1)?.trim() ?? 'Cloud';
        return LedgerEntry(
          id: id,
          at: at,
          source: PaymentSource.cloud,
          kind: plan,
          showroom: showroomOf(),
          target: target,
          amountPkr: amount,
          method: d['method'] as String? ?? '',
          tid: d['tid'] as String? ?? '',
          recordedBy: action == 'paid plan started' ? 'Cloud Approve (paid first)' : 'Cloud payment',
          detail: detail,
        );
      default:
        return null;
    }
  }
}

/// Totals of one Pakistan month.
typedef MonthTotal = ({String month, int licensePkr, int cloudPkr, int count});

/// The payments ledger (LM03): every offline license and Cloud payment in
/// `billing_log`, newest first, with totals per month.
class PaymentLedger {
  PaymentLedger(this._store);

  final DocStore _store;

  Future<List<LedgerEntry>> list() async {
    final all = [
      for (final d in await _store.list('billing_log'))
        if (LedgerEntry.fromLog(d.id, d.data) case final e?) e,
    ];
    all.sort((a, b) {
      final c = b.at.compareTo(a.at);
      return c != 0 ? c : b.seq.compareTo(a.seq);
    });
    return all;
  }

  /// The payments of one showroom (licenses) or workspace (Cloud).
  static List<LedgerEntry> forTarget(List<LedgerEntry> all, Set<String> targets) =>
      [for (final e in all) if (targets.contains(e.target)) e];

  /// One row per month, newest first.
  static List<MonthTotal> totalsByMonth(List<LedgerEntry> entries) {
    final by = <String, MonthTotal>{};
    for (final e in entries) {
      final t = by[e.month] ?? (month: e.month, licensePkr: 0, cloudPkr: 0, count: 0);
      by[e.month] = (
        month: e.month,
        licensePkr: t.licensePkr + (e.source == PaymentSource.license ? e.amountPkr : 0),
        cloudPkr: t.cloudPkr + (e.source == PaymentSource.cloud ? e.amountPkr : 0),
        count: t.count + 1,
      );
    }
    return by.values.toList()..sort((a, b) => b.month.compareTo(a.month));
  }
}
// Authored by: Moazzam Samoo
