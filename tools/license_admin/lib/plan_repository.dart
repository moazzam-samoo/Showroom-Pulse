import 'firestore_rest.dart';

/// What the owner types for a Cloud plan.
class PlanInput {
  const PlanInput({required this.name, required this.days, required this.pricePkr, this.phones = 1});
  final String name;

  /// How long one payment lasts (30, 180, 365, or any number).
  final int days;
  final int pricePkr;

  /// Owner phones included.
  final int phones;
}

/// A Cloud plan as stored in Firestore `plans/<id>` (plan §4.6). The
/// Windows app's Go Online wizard reads the active ones, sorted by [order].
class CloudPlan {
  const CloudPlan({
    required this.id,
    required this.name,
    required this.days,
    required this.pricePkr,
    required this.phones,
    required this.active,
    required this.order,
    required this.updatedAt,
    this.history = const [],
  });

  /// Earlier terms, oldest first: each held until its `until` (UTC).
  final List<PlanTerms> history;

  /// The days, price and phones in force at [t] (null: now). An owner who
  /// paid before an edit gets what the plan said then.
  PlanTerms termsAt(DateTime? t) {
    if (t != null) {
      for (final h in history) {
        if (t.isBefore(h.until!)) return h;
      }
    }
    return PlanTerms(days: days, pricePkr: pricePkr, phones: phones);
  }

  final String id;
  final String name;
  final int days;
  final int pricePkr;
  final int phones;

  /// A hidden plan (false) is not offered; it is never deleted.
  final bool active;
  final int order;
  final DateTime updatedAt;

  Map<String, Object?> toDoc() => {
        'name': name,
        'days': days,
        'pricePkr': pricePkr,
        'phones': phones,
        'active': active,
        'order': order,
        'updatedAt': updatedAt,
        if (history.isNotEmpty) 'history': [for (final h in history) h.toDoc()],
      };

  static CloudPlan fromDoc(String id, Map<String, Object?> d) => CloudPlan(
        id: id,
        name: d['name'] as String? ?? '',
        days: d['days'] as int? ?? 0,
        pricePkr: d['pricePkr'] as int? ?? 0,
        phones: d['phones'] as int? ?? 1,
        active: d['active'] as bool? ?? false,
        order: d['order'] as int? ?? 0,
        updatedAt: d['updatedAt'] as DateTime? ?? DateTime.utc(2000),
        history: [
          for (final h in d['history'] as List? ?? const [])
            if (h is Map) PlanTerms.fromDoc(h.cast<String, Object?>()),
        ],
      );

  CloudPlan copyWith({PlanInput? input, bool? active, int? order, DateTime? updatedAt, List<PlanTerms>? history}) =>
      CloudPlan(
        id: id,
        name: input?.name.trim() ?? name,
        days: input?.days ?? days,
        pricePkr: input?.pricePkr ?? pricePkr,
        phones: input?.phones ?? phones,
        active: active ?? this.active,
        order: order ?? this.order,
        updatedAt: updatedAt ?? this.updatedAt,
        history: history ?? this.history,
      );
}

/// What a plan gave for its price at one time.
class PlanTerms {
  const PlanTerms({required this.days, required this.pricePkr, required this.phones, this.until});
  final int days;
  final int pricePkr;
  final int phones;

  /// When these terms stopped (null: still in force).
  final DateTime? until;

  Map<String, Object?> toDoc() => {'days': days, 'pricePkr': pricePkr, 'phones': phones, 'until': until};

  static PlanTerms fromDoc(Map<String, Object?> d) => PlanTerms(
        days: d['days'] as int? ?? 0,
        pricePkr: d['pricePkr'] as int? ?? 0,
        phones: d['phones'] as int? ?? 1,
        until: d['until'] as DateTime? ?? DateTime.utc(2000),
      );
}

/// Trial and billing settings in `billing/config` (plan §4.6).
class BillingConfig {
  const BillingConfig({
    this.trialDays = 15,
    this.deleteAfterDays = 5,
    this.lifetimeDiscountPercent = 20,
    this.currency = 'PKR',
    this.jazzCash = '',
    this.easyPaisa = '',
    this.bankName = '',
    this.accountTitle = '',
    this.accountNumber = '',
  });

  /// Free trial length for a new Cloud workspace.
  final int trialDays;

  /// Days after an unpaid trial before the cloud copy is deleted.
  final int deleteAfterDays;

  /// Discount on every Cloud plan for a customer who owns a Lifetime license.
  final int lifetimeDiscountPercent;
  final String currency;

  /// Where owners send payments (shown in the app's Pay / Renew).
  final String jazzCash;
  final String easyPaisa;
  final String bankName;
  final String accountTitle;

  /// Account number or IBAN.
  final String accountNumber;

  bool get hasPaymentAccount =>
      jazzCash.isNotEmpty || easyPaisa.isNotEmpty || (bankName.isNotEmpty && accountNumber.isNotEmpty);

  /// The price a customer pays for a plan priced [pricePkr].
  int priceFor(int pricePkr, {required bool lifetime}) =>
      lifetime ? (pricePkr * (100 - lifetimeDiscountPercent) / 100).round() : pricePkr;

  static BillingConfig fromDoc(Map<String, Object?> d) => BillingConfig(
        trialDays: d['trialDays'] as int? ?? 15,
        deleteAfterDays: d['deleteAfterDays'] as int? ?? 5,
        lifetimeDiscountPercent: d['lifetimeDiscountPercent'] as int? ?? 20,
        currency: d['currency'] as String? ?? 'PKR',
        jazzCash: d['jazzCash'] as String? ?? '',
        easyPaisa: d['easyPaisa'] as String? ?? '',
        bankName: d['bankName'] as String? ?? '',
        accountTitle: d['accountTitle'] as String? ?? '',
        accountNumber: d['accountNumber'] as String? ?? '',
      );
}

/// Cloud plans and trial settings: the License Manager's "Plans" tab.
/// Every change is logged in `billing_log`.
class PlanRepository {
  PlanRepository(this._store, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DocStore _store;
  final DateTime Function() _clock;

  DateTime get _now => _clock().toUtc();

  /// All plans in the order the app shows them; [activeOnly] skips hidden ones.
  Future<List<CloudPlan>> list({bool activeOnly = false}) async {
    final all = [
      for (final d in await _store.list('plans')) CloudPlan.fromDoc(d.id, d.data),
    ].where((p) => !activeOnly || p.active).toList();
    all.sort((a, b) {
      final c = a.order.compareTo(b.order);
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return all;
  }

  Future<CloudPlan> add(PlanInput input) async {
    final all = await list();
    _validate(input, all);
    final order = all.isEmpty ? 1 : all.map((p) => p.order).reduce((a, b) => a > b ? a : b) + 1;
    final doc = CloudPlan(
      id: '',
      name: input.name.trim(),
      days: input.days,
      pricePkr: input.pricePkr,
      phones: input.phones,
      active: true,
      order: order,
      updatedAt: _now,
    ).toDoc();
    final id = await _store.add('plans', doc);
    await _log('plan added', id, _describe(input));
    return CloudPlan.fromDoc(id, doc);
  }

  Future<CloudPlan> update(String id, PlanInput input) async {
    final all = await list();
    final old = _find(all, id);
    _validate(input, all, selfId: id);
    final changed = old.days != input.days || old.pricePkr != input.pricePkr || old.phones != input.phones;
    final p = old.copyWith(
      input: input,
      updatedAt: _now,
      // Kept so a payment sent before the edit gets the old terms.
      history: changed
          ? [...old.history, PlanTerms(days: old.days, pricePkr: old.pricePkr, phones: old.phones, until: _now)]
          : null,
    );
    await _store.set('plans/$id', p.toDoc());
    await _log('plan edited', id, _describe(input));
    return p;
  }

  Future<CloudPlan> setActive(String id, bool active) async {
    final p = _find(await list(), id).copyWith(active: active, updatedAt: _now);
    await _store.set('plans/$id', p.toDoc());
    await _log(active ? 'plan shown' : 'plan hidden', id, p.name);
    return p;
  }

  /// Moves a plan one place up ([delta] = -1) or down (+1) in the list.
  Future<void> move(String id, int delta) async {
    final all = await list();
    final i = all.indexWhere((p) => p.id == id);
    if (i < 0) throw ArgumentError('Plan not found.');
    final j = i + delta.sign;
    if (j < 0 || j >= all.length) return;
    final a = all[i];
    final b = all[j];
    // Distinct orders even if old data had equal ones.
    final (oa, ob) = a.order == b.order ? (b.order + delta.sign, a.order) : (b.order, a.order);
    await _store.set('plans/${a.id}', a.copyWith(order: oa, updatedAt: _now).toDoc());
    await _store.set('plans/${b.id}', b.copyWith(order: ob, updatedAt: _now).toDoc());
  }

  Future<BillingConfig> config() async {
    final d = await _store.get('billing/config');
    return d == null ? const BillingConfig() : BillingConfig.fromDoc(d);
  }

  Future<BillingConfig> saveConfig(BillingConfig c) async {
    if (c.trialDays < 1 || c.trialDays > 90) throw ArgumentError('Trial days must be 1 to 90.');
    if (c.deleteAfterDays < 1 || c.deleteAfterDays > 60) {
      throw ArgumentError('Days before delete must be 1 to 60.');
    }
    if (c.lifetimeDiscountPercent < 0 || c.lifetimeDiscountPercent > 100) {
      throw ArgumentError('Lifetime discount must be 0 to 100%.');
    }
    await _store.set('billing/config', {
      'trialDays': c.trialDays,
      'deleteAfterDays': c.deleteAfterDays,
      'lifetimeDiscountPercent': c.lifetimeDiscountPercent,
      'currency': c.currency,
      'jazzCash': c.jazzCash.trim(),
      'easyPaisa': c.easyPaisa.trim(),
      'bankName': c.bankName.trim(),
      'accountTitle': c.accountTitle.trim(),
      'accountNumber': c.accountNumber.trim(),
      'updatedAt': _now,
    });
    await _log('settings saved', 'config',
        'trial ${c.trialDays} days, delete after ${c.deleteAfterDays} days, Lifetime discount ${c.lifetimeDiscountPercent}%');
    return config();
  }

  CloudPlan _find(List<CloudPlan> all, String id) =>
      all.where((p) => p.id == id).firstOrNull ?? (throw ArgumentError('Plan not found.'));

  void _validate(PlanInput p, List<CloudPlan> all, {String? selfId}) {
    final name = p.name.trim();
    if (name.isEmpty) throw ArgumentError('Enter the plan name.');
    if (p.days < 1 || p.days > 3650) throw ArgumentError('Duration must be 1 to 3650 days.');
    if (p.pricePkr < 1) throw ArgumentError('Enter a price above 0.');
    if (p.phones < 1 || p.phones > 50) throw ArgumentError('Number of phones must be 1 to 50.');
    final clash = all.where((o) => o.id != selfId && o.name.trim().toLowerCase() == name.toLowerCase());
    if (clash.isNotEmpty) throw ArgumentError('A plan named "${clash.first.name}" already exists.');
  }

  static String _describe(PlanInput p) => '${p.name.trim()}: ${p.days} days, Rs ${p.pricePkr}, ${p.phones} phones';

  Future<void> _log(String action, String target, String detail) =>
      _store.add('billing_log', {'at': _now, 'action': action, 'target': target, 'detail': detail});
}
// Authored by: Moazzam Samoo
