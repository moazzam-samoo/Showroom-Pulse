import 'package:showroom_domain/showroom_domain.dart';

import 'firestore_rest.dart';

export 'package:showroom_domain/showroom_domain.dart' show BillingPeriod, CloudBilling;

/// What the owner types for a Cloud plan category (Basic, Pro, Max): a
/// price per period (0 = that period is not sold) and what it includes.
class PlanInput {
  const PlanInput({
    required this.name,
    required this.prices,
    this.phones = 1,
    this.branches = 1,
    this.staff = 2,
    this.prioritySupport = false,
  });
  final String name;
  final Map<BillingPeriod, int> prices;

  /// Owner phones included.
  final int phones;

  /// Branches included (at most 3, owner decision; used from R2).
  final int branches;

  /// Staff logins included (used from R2).
  final int staff;
  final bool prioritySupport;
}

/// What a category gives for its prices; the current terms, or earlier
/// ones kept in the plan's history.
class PlanTerms {
  const PlanTerms({
    required this.prices,
    required this.phones,
    this.branches = 1,
    this.staff = 2,
    this.prioritySupport = false,
    this.until,
  });
  final Map<BillingPeriod, int> prices;
  final int phones;
  final int branches;
  final int staff;
  final bool prioritySupport;

  /// When these terms stopped (null: still in force).
  final DateTime? until;

  /// The price of [period]; 0 when it is not sold.
  int priceFor(BillingPeriod period) => prices[period] ?? 0;

  /// The periods sold, shortest first.
  List<BillingPeriod> get periods => [for (final p in BillingPeriod.values) if (priceFor(p) > 0) p];

  Map<String, Object?> toDoc() => {
        'prices': {for (final p in BillingPeriod.values) p.name: priceFor(p)},
        'phones': phones,
        'branches': branches,
        'staff': staff,
        'support': prioritySupport ? 'priority' : 'normal',
        if (until != null) 'until': until,
      };

  static PlanTerms fromDoc(Map<String, Object?> d) => PlanTerms(
        prices: _prices(d),
        phones: d['phones'] as int? ?? 1,
        branches: d['branches'] as int? ?? 1,
        staff: d['staff'] as int? ?? 2,
        prioritySupport: d['support'] == 'priority',
        until: d['until'] as DateTime?,
      );

  /// `prices`, or a plan saved before categories (`days` + `pricePkr`).
  static Map<BillingPeriod, int> _prices(Map<String, Object?> d) {
    final m = d['prices'];
    if (m is Map) {
      return {
        for (final p in BillingPeriod.values)
          if (m[p.name] is num) p: (m[p.name] as num).toInt(),
      };
    }
    final period = switch (d['days']) { 30 => BillingPeriod.monthly, 180 => BillingPeriod.sixMonths, 365 => BillingPeriod.yearly, _ => null };
    final price = d['pricePkr'];
    return period == null || price is! int ? const {} : {period: price};
  }
}

/// A Cloud plan category as stored in Firestore `plans/<id>` (plan §4.6).
/// The Windows app reads the active ones, sorted by [order], which is also
/// the rank: a category further down the list is a higher one.
class CloudPlan {
  const CloudPlan({
    required this.id,
    required this.name,
    required this.terms,
    required this.active,
    required this.order,
    required this.updatedAt,
    this.history = const [],
  });

  final String id;
  final String name;

  /// What it gives now.
  final PlanTerms terms;

  /// Earlier terms, oldest first: each held until its `until` (UTC).
  final List<PlanTerms> history;

  /// A hidden plan (false) is not offered; it is never deleted.
  final bool active;
  final int order;
  final DateTime updatedAt;

  int priceFor(BillingPeriod period) => terms.priceFor(period);
  List<BillingPeriod> get periods => terms.periods;
  int get phones => terms.phones;
  int get branches => terms.branches;
  int get staff => terms.staff;
  bool get prioritySupport => terms.prioritySupport;

  /// The terms in force at [t] (null: now). An owner who paid before an
  /// edit gets what the plan said then.
  PlanTerms termsAt(DateTime? t) {
    if (t != null) {
      for (final h in history) {
        if (h.until != null && t.isBefore(h.until!)) return h;
      }
    }
    return terms;
  }

  Map<String, Object?> toDoc() => {
        'name': name,
        ...terms.toDoc(),
        'active': active,
        'order': order,
        'updatedAt': updatedAt,
        if (history.isNotEmpty) 'history': [for (final h in history) h.toDoc()],
      };

  static CloudPlan fromDoc(String id, Map<String, Object?> d) => CloudPlan(
        id: id,
        name: d['name'] as String? ?? '',
        terms: PlanTerms.fromDoc(d),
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
        terms: input == null ? terms : _termsOf(input),
        active: active ?? this.active,
        order: order ?? this.order,
        updatedAt: updatedAt ?? this.updatedAt,
        history: history ?? this.history,
      );
}

PlanTerms _termsOf(PlanInput i) => PlanTerms(
      prices: {for (final p in BillingPeriod.values) p: i.prices[p] ?? 0},
      phones: i.phones,
      branches: i.branches,
      staff: i.staff,
      prioritySupport: i.prioritySupport,
    );

/// Trial and billing settings in `billing/config` (plan §4.6).
class BillingConfig {
  const BillingConfig({
    this.trialDays = 15,
    this.deleteAfterDays = 5,
    this.lifetimeDiscountPercent = 20,
    this.currency = 'PKR',
    this.jazzCash = '',
    this.jazzCashTitle = '',
    this.easyPaisa = '',
    this.easyPaisaTitle = '',
    this.bankName = '',
    this.accountTitle = '',
    this.accountNumber = '',
    this.iban = '',
    this.lifetimePricePkr = 0,
    this.extensionMonthly = 0,
    this.extensionSixMonths = 0,
    this.extensionYearly = 0,
    this.whatsapp = defaultWhatsApp,
    this.autoApproveTrials = false,
  });

  /// The owner's WhatsApp number (decision 9 December 2026), until changed here.
  static const defaultWhatsApp = '0323-2224008';

  /// Free trial length for a new Cloud workspace.
  final int trialDays;

  /// Days after an unpaid trial before the cloud copy is deleted.
  final int deleteAfterDays;

  /// Discount on every Cloud plan for a customer who owns a Lifetime license.
  final int lifetimeDiscountPercent;
  final String currency;

  /// Where owners send payments (shown in the app's Pay / Renew).
  final String jazzCash;

  /// The name the JazzCash / EasyPaisa account is registered in.
  final String jazzCashTitle;
  final String easyPaisa;
  final String easyPaisaTitle;
  final String bankName;
  final String accountTitle;
  final String accountNumber;

  /// The bank account's IBAN (with or instead of the account number).
  final String iban;

  /// Windows Lifetime license price on the website and in the app (0 = not sold yet:
  /// the website says "Ask for the price").
  final int lifetimePricePkr;

  /// Windows license extension prices (0 = ask on WhatsApp).
  final int extensionMonthly;
  final int extensionSixMonths;
  final int extensionYearly;

  /// Where customers message: website, app and License Manager build the link from it.
  final String whatsapp;

  /// Free trials started without the developer. Not used yet: every trial is approved
  /// by hand until the trusted signer exists (plan §9).
  final bool autoApproveTrials;

  Map<String, int> get _extensions =>
      {'monthly': extensionMonthly, 'sixMonths': extensionSixMonths, 'yearly': extensionYearly};

  bool get hasPaymentAccount =>
      jazzCash.isNotEmpty ||
      easyPaisa.isNotEmpty ||
      (bankName.isNotEmpty && (accountNumber.isNotEmpty || iban.isNotEmpty));

  /// The price a customer pays for a plan priced [pricePkr].
  int priceFor(int pricePkr, {required bool lifetime}) =>
      lifetime ? CloudBilling.withDiscount(pricePkr, percent: lifetimeDiscountPercent) : pricePkr;

  static BillingConfig fromDoc(Map<String, Object?> d) => BillingConfig(
        trialDays: d['trialDays'] as int? ?? 15,
        deleteAfterDays: d['deleteAfterDays'] as int? ?? 5,
        lifetimeDiscountPercent: d['lifetimeDiscountPercent'] as int? ?? 20,
        currency: d['currency'] as String? ?? 'PKR',
        jazzCash: d['jazzCash'] as String? ?? '',
        jazzCashTitle: d['jazzCashTitle'] as String? ?? '',
        easyPaisa: d['easyPaisa'] as String? ?? '',
        easyPaisaTitle: d['easyPaisaTitle'] as String? ?? '',
        bankName: d['bankName'] as String? ?? '',
        accountTitle: d['accountTitle'] as String? ?? '',
        accountNumber: d['accountNumber'] as String? ?? '',
        iban: d['iban'] as String? ?? '',
        lifetimePricePkr: d['lifetimePricePkr'] as int? ?? 0,
        extensionMonthly: (d['extensions'] as Map?)?['monthly'] as int? ?? 0,
        extensionSixMonths: (d['extensions'] as Map?)?['sixMonths'] as int? ?? 0,
        extensionYearly: (d['extensions'] as Map?)?['yearly'] as int? ?? 0,
        whatsapp: d['whatsapp'] as String? ?? defaultWhatsApp,
        autoApproveTrials: d['autoApproveTrials'] == true,
      );

  /// A Pakistani mobile in any format (+92 300…, 0300-…) as 03XX-XXXXXXX, or null.
  static String? formatWhatsApp(String raw) {
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.startsWith('92')) digits = '0${digits.substring(2)}';
    if (!RegExp(r'^03[0-9]{9}$').hasMatch(digits)) return null;
    return '${digits.substring(0, 4)}-${digits.substring(4)}';
  }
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
      terms: _termsOf(input),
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
    final t = _termsOf(input);
    final o = old.terms;
    final changed = o.phones != t.phones ||
        o.branches != t.branches ||
        o.staff != t.staff ||
        o.prioritySupport != t.prioritySupport ||
        BillingPeriod.values.any((p) => o.priceFor(p) != t.priceFor(p));
    final p = old.copyWith(
      input: input,
      updatedAt: _now,
      // Kept so a payment sent before the edit gets the old terms.
      history: changed
          ? [
              ...old.history,
              PlanTerms(
                  prices: o.prices,
                  phones: o.phones,
                  branches: o.branches,
                  staff: o.staff,
                  prioritySupport: o.prioritySupport,
                  until: _now),
            ]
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
    if (c.lifetimePricePkr < 0 || c._extensions.values.any((v) => v < 0)) {
      throw ArgumentError('A price cannot be below 0.');
    }
    final whatsapp = BillingConfig.formatWhatsApp(c.whatsapp);
    if (whatsapp == null) throw ArgumentError('Enter the WhatsApp number as 03XX-XXXXXXX.');
    // A price edit keeps the old prices (a request shows the price it was sent with).
    final old = await _store.get('billing/config');
    final history = [...((old?['history'] as List?) ?? const [])];
    if (old != null) {
      final before = BillingConfig.fromDoc(old);
      if (before.lifetimePricePkr != c.lifetimePricePkr || !_sameMap(before._extensions, c._extensions)) {
        history.add({'lifetimePricePkr': before.lifetimePricePkr, 'extensions': before._extensions, 'until': _now});
      }
    }
    await _store.set('billing/config', {
      'trialDays': c.trialDays,
      'deleteAfterDays': c.deleteAfterDays,
      'lifetimeDiscountPercent': c.lifetimeDiscountPercent,
      'currency': c.currency,
      'jazzCash': c.jazzCash.trim(),
      'jazzCashTitle': c.jazzCashTitle.trim(),
      'easyPaisa': c.easyPaisa.trim(),
      'easyPaisaTitle': c.easyPaisaTitle.trim(),
      'bankName': c.bankName.trim(),
      'accountTitle': c.accountTitle.trim(),
      'accountNumber': c.accountNumber.trim(),
      'iban': c.iban.trim(),
      'lifetimePricePkr': c.lifetimePricePkr,
      'extensions': c._extensions,
      'whatsapp': whatsapp,
      'autoApproveTrials': c.autoApproveTrials,
      if (history.isNotEmpty) 'history': history,
      'updatedAt': _now,
    });
    await _log('settings saved', 'config',
        'trial ${c.trialDays} days, delete after ${c.deleteAfterDays} days, Lifetime discount ${c.lifetimeDiscountPercent}%, '
        'Lifetime Rs ${c.lifetimePricePkr}, extensions Rs ${c.extensionMonthly} / ${c.extensionSixMonths} / ${c.extensionYearly}, '
        'WhatsApp $whatsapp');
    return config();
  }

  static bool _sameMap(Map<String, int> a, Map<String, int> b) => a.keys.every((k) => a[k] == b[k]);

  CloudPlan _find(List<CloudPlan> all, String id) =>
      all.where((p) => p.id == id).firstOrNull ?? (throw ArgumentError('Plan not found.'));

  void _validate(PlanInput p, List<CloudPlan> all, {String? selfId}) {
    final name = p.name.trim();
    if (name.isEmpty) throw ArgumentError('Enter the plan name.');
    if (p.prices.values.any((v) => v < 0)) throw ArgumentError('A price cannot be below 0.');
    if (!p.prices.values.any((v) => v > 0)) {
      throw ArgumentError('Enter a price above 0 for at least one period (Monthly, 6 Months or Yearly).');
    }
    if (p.phones < 1 || p.phones > 50) throw ArgumentError('Number of phones must be 1 to 50.');
    if (p.branches < 1 || p.branches > 3) throw ArgumentError('Number of branches must be 1 to 3.');
    if (p.staff < 0 || p.staff > 50) throw ArgumentError('Number of staff logins must be 0 to 50.');
    final clash = all.where((o) => o.id != selfId && o.name.trim().toLowerCase() == name.toLowerCase());
    if (clash.isNotEmpty) throw ArgumentError('A plan named "${clash.first.name}" already exists.');
  }

  static String _describe(PlanInput p) => '${p.name.trim()}: '
      '${[for (final e in BillingPeriod.values) if ((p.prices[e] ?? 0) > 0) '${e.label} Rs ${p.prices[e]}'].join(', ')}; '
      '${p.phones} phones, ${p.branches} branches, ${p.staff} staff, ${p.prioritySupport ? 'priority' : 'normal'} support';

  Future<void> _log(String action, String target, String detail) =>
      _store.add('billing_log', {'at': _now, 'action': action, 'target': target, 'detail': detail});
}
// Authored by: Moazzam Samoo
