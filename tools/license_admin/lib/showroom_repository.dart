import 'package:showroom_license/showroom_license.dart';

import 'license_admin.dart';

/// Status of a client showroom in the License Manager.
enum ShowroomStatus { readOnly, grace, expiringSoon, active, disabled }

/// What the owner types for a showroom.
class ShowroomInput {
  const ShowroomInput({
    required this.name,
    this.owner = '',
    this.phone = '',
    this.city = '',
    this.notes = '',
    required this.devices,
    this.plan = LicensePlan.offline,
    this.branches = 1,
    this.features = const [],
  });

  final String name;
  final String owner;
  final String phone;
  final String city;
  final String notes;
  final List<String> devices;
  final LicensePlan plan;
  final int branches;
  final List<String> features;
}

/// A client showroom as stored in Firestore `showrooms/<id>`.
class Showroom {
  Showroom({
    required this.id,
    required this.name,
    required this.owner,
    required this.phone,
    required this.city,
    required this.notes,
    required this.devices,
    required this.plan,
    required this.branches,
    required this.features,
    required this.licenseId,
    required this.validUntil,
    required this.disabled,
    required this.lastToken,
    required this.createdAt,
    required this.updatedAt,
    this.trial = false,
  });

  final String id;
  final String name;
  final String owner;
  final String phone;
  final String city;
  final String notes;
  final List<String> devices;
  final LicensePlan plan;
  final int branches;
  final List<String> features;
  final String licenseId;

  /// Last valid day (UTC date).
  final DateTime validUntil;
  final bool disabled;

  /// The current license code (also the renewal code for offline clients).
  final String lastToken;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// A free trial license: no grace after [validUntil]. A paid renewal ends it.
  final bool trial;

  Map<String, Object?> toDoc() => {
        'name': name,
        'owner': owner,
        'phone': phone,
        'city': city,
        'notes': notes,
        'devices': devices,
        'plan': plan.name,
        'branches': branches,
        'features': features,
        'licenseId': licenseId,
        'validUntil': formatIsoDate(validUntil),
        'disabled': disabled,
        'lastToken': lastToken,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'trial': trial,
      };

  static Showroom fromDoc(String id, Map<String, Object?> d) => Showroom(
        id: id,
        name: d['name'] as String? ?? '',
        owner: d['owner'] as String? ?? '',
        phone: d['phone'] as String? ?? '',
        city: d['city'] as String? ?? '',
        notes: d['notes'] as String? ?? '',
        devices: (d['devices'] as List? ?? const []).cast<String>(),
        plan: LicensePlan.values.byName(d['plan'] as String? ?? 'offline'),
        branches: d['branches'] as int? ?? 1,
        features: (d['features'] as List? ?? const []).cast<String>(),
        licenseId: d['licenseId'] as String? ?? '',
        validUntil: parseUntil(d['validUntil'] as String? ?? '2000-01-01', DateTime(2000)),
        disabled: d['disabled'] as bool? ?? false,
        lastToken: d['lastToken'] as String? ?? '',
        createdAt: d['createdAt'] as DateTime? ?? DateTime.utc(2000),
        updatedAt: d['updatedAt'] as DateTime? ?? DateTime.utc(2000),
        trial: d['trial'] as bool? ?? false,
      );
}

/// One line of a showroom's history (`showrooms/<id>/history`).
class HistoryEntry {
  const HistoryEntry({
    required this.at,
    required this.action,
    required this.validUntil,
    required this.amount,
    required this.note,
    required this.licenseId,
    this.seq = 0,
  });

  final DateTime at;

  /// created, renewed, edited, disabled
  final String action;
  final DateTime? validUntil;

  /// Payment received in PKR (0 when none).
  final int amount;
  final String note;
  final String licenseId;
  final int seq;

  static HistoryEntry fromDoc(Map<String, Object?> d) => HistoryEntry(
        at: d['at'] as DateTime? ?? DateTime.utc(2000),
        action: d['action'] as String? ?? '',
        validUntil: d['validUntil'] == null
            ? null
            : parseUntil(d['validUntil'] as String, DateTime(2000)),
        amount: d['amount'] as int? ?? 0,
        note: d['note'] as String? ?? '',
        licenseId: d['licenseId'] as String? ?? '',
        seq: d['seq'] as int? ?? 0,
      );
}

/// A PC in the old `allowed_devices` list that no showroom covers yet.
typedef LegacyDevice = ({String id, bool active});

String formatIsoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// `04 Dec 2027`
String formatDisplayDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';

/// Client showrooms and their licenses: the License Manager's logic.
/// Every change signs a license, publishes it to `licenses/<PC id>` (the
/// client app picks it up online) and writes a history line.
class ShowroomRepository {
  ShowroomRepository(this._store, {required this.privateKey, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final DocStore _store;
  final String privateKey;
  final DateTime Function() _clock;

  /// Today's date (UTC midnight) by the repository's clock.
  DateTime get today => _today;

  DateTime get _today {
    final n = _clock();
    return DateTime.utc(n.year, n.month, n.day);
  }

  ShowroomStatus statusOf(Showroom s) {
    if (s.disabled) return ShowroomStatus.disabled;
    return switch (LicensePolicy.stateOn(s.validUntil, _clock(), trial: s.trial).state) {
      LicenseState.expiringSoon => ShowroomStatus.expiringSoon,
      LicenseState.grace => ShowroomStatus.grace,
      LicenseState.readOnly => ShowroomStatus.readOnly,
      _ => ShowroomStatus.active,
    };
  }

  /// Days until the last valid day (negative after it).
  int daysLeft(Showroom s) => LicensePolicy.stateOn(s.validUntil, _clock(), trial: s.trial).daysLeft;

  Map<ShowroomStatus, int> counts(List<Showroom> all) => {
        for (final st in ShowroomStatus.values)
          st: all.where((s) => statusOf(s) == st).length,
      };

  /// All showrooms, most urgent first (earliest end date; disabled last).
  Future<List<Showroom>> list() async {
    final all = [
      for (final d in await _store.list('showrooms')) Showroom.fromDoc(d.id, d.data),
    ];
    all.sort((a, b) {
      if (a.disabled != b.disabled) return a.disabled ? 1 : -1;
      final c = a.validUntil.compareTo(b.validUntil);
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return all;
  }

  Future<Showroom?> get(String id) async {
    final d = await _store.get('showrooms/$id');
    return d == null ? null : Showroom.fromDoc(id, d);
  }

  Future<List<HistoryEntry>> history(String id) async {
    final h = [
      for (final d in await _store.list('showrooms/$id/history')) HistoryEntry.fromDoc(d.data),
    ];
    h.sort((a, b) {
      final c = b.at.compareTo(a.at);
      return c != 0 ? c : b.seq.compareTo(a.seq);
    });
    return h;
  }

  /// Free trials that end within [days] days (today included) and are not
  /// disabled, soonest first: the developer's follow-up list.
  List<Showroom> trialsEnding(List<Showroom> all, {int days = 3}) {
    final list = [
      for (final s in all)
        if (s.trial && !s.disabled && daysLeft(s) >= 0 && daysLeft(s) <= days) s,
    ];
    list.sort((a, b) => a.validUntil.compareTo(b.validUntil));
    return list;
  }

  /// Old PCs (`allowed_devices`) not covered by any showroom yet.
  Future<List<LegacyDevice>> legacyDevices() async {
    final covered = {for (final s in await list()) ...s.devices};
    final old = [
      for (final d in await _store.list('allowed_devices'))
        if (!covered.contains(LicenseData.normalizeDevice(d.id)))
          (id: d.id, active: d.data['active'] == true),
    ];
    old.sort((a, b) => a.id.compareTo(b.id));
    return old;
  }

  List<String> _cleanDevices(List<String> devices) => devices
      .map(LicenseData.normalizeDevice)
      .where((d) => d.isNotEmpty)
      .toSet()
      .toList();

  Future<void> _validate(ShowroomInput input, List<String> devices, {String? selfId}) async {
    if (input.name.trim().isEmpty) throw ArgumentError('Enter the showroom name.');
    if (devices.isEmpty) throw ArgumentError('Add at least one PC ID.');
    if (input.branches < 1) throw ArgumentError('Branches must be 1 or more.');
    for (final other in await list()) {
      if (other.id == selfId) continue;
      final clash = other.devices.where(devices.contains).toList();
      if (clash.isNotEmpty) {
        throw ArgumentError('PC ${clash.first} already belongs to ${other.name}.');
      }
    }
  }

  String _newLicenseId() {
    final t = _today;
    String two(int v) => v.toString().padLeft(2, '0');
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(16).toUpperCase();
    return 'LIC-${t.year}${two(t.month)}${two(t.day)}-${stamp.substring(stamp.length - 5)}';
  }

  Future<String> _signAndPublish({
    required String name,
    required List<String> devices,
    required LicensePlan plan,
    required int branches,
    required List<String> features,
    required String licenseId,
    required DateTime validUntil,
    bool suspended = false,
    bool trial = false,
  }) async {
    final data = LicenseData(
      licenseId: licenseId,
      showroom: name.trim(),
      devices: devices,
      plan: plan,
      branches: branches,
      features: features,
      issuedAt: _today,
      validUntil: validUntil,
      suspended: suspended,
      trial: trial,
    );
    final token = LicenseToken.sign(data, privateKey);
    await publishLicense(_store, token: token, data: data);
    return token;
  }

  /// Switches the PCs of showroom [id] off in the old `allowed_devices`
  /// list, so the old check can no longer open the app on them (for example
  /// after someone deletes the signed license from the PC).
  Future<void> _retireLegacy(String id, List<String> devices) async {
    for (final d in await _store.list('allowed_devices')) {
      if (!devices.contains(LicenseData.normalizeDevice(d.id))) continue;
      if (d.data['active'] == false && d.data['movedTo'] == id) continue;
      await _store.set('allowed_devices/${d.id}', {
        ...d.data,
        'active': false,
        'movedTo': id,
        'movedAt': _clock().toUtc(),
      });
    }
  }

  /// Last history seq given out: the Windows clock can return the same
  /// microsecond twice, so each seq is at least one above the last.
  static int _lastSeq = 0;

  static int _nextSeq() {
    final now = DateTime.now().microsecondsSinceEpoch;
    _lastSeq = now > _lastSeq ? now : _lastSeq + 1;
    return _lastSeq;
  }

  Future<void> _log(String id, String action, Showroom s, {int amount = 0, String note = ''}) =>
      _store.add('showrooms/$id/history', {
        'at': _clock().toUtc(),
        'seq': _nextSeq(),
        'action': action,
        'validUntil': formatIsoDate(s.validUntil),
        'amount': amount,
        'note': note,
        'licenseId': s.licenseId,
      });

  /// A payment for an offline license in `billing_log`, read by the
  /// payments ledger (LM03). Approved website requests write their own line.
  Future<void> _logPayment(Showroom s, String kind,
      {required int amount, required String method, required String tid, required String note}) async {
    if (amount <= 0) return;
    await _store.add('billing_log', {
      'at': _clock().toUtc(),
      'seq': _nextSeq(),
      'action': 'license_paid',
      'target': s.id,
      'detail': '${s.name}: $kind, Rs $amount${method.trim().isEmpty ? '' : ' by ${method.trim()}'}'
          '${tid.trim().isEmpty ? '' : ' (TID ${tid.trim()})'}, until ${formatIsoDate(s.validUntil)}',
      'kind': kind,
      'showroom': s.name,
      'pcId': s.devices.isEmpty ? '' : s.devices.first,
      'amountPkr': amount,
      'method': method.trim(),
      'tid': tid.trim(),
      'note': note.trim(),
    });
  }

  /// Adds a client and publishes its first license. [period] is
  /// `+<n>d`, `+<n>m` or `YYYY-MM-DD`. A payment ([amount]) also goes in the
  /// ledger unless [logPayment] is false (the caller logs it).
  Future<Showroom> create(ShowroomInput input,
      {required String period,
      int amount = 0,
      String note = '',
      bool trial = false,
      String method = '',
      String tid = '',
      bool logPayment = true}) async {
    final devices = _cleanDevices(input.devices);
    await _validate(input, devices);
    final until = parseUntil(period, _today);
    final licenseId = _newLicenseId();
    final token = await _signAndPublish(
      name: input.name,
      devices: devices,
      plan: input.plan,
      branches: input.branches,
      features: input.features,
      licenseId: licenseId,
      validUntil: until,
      trial: trial,
    );
    final now = _clock().toUtc();
    final draft = Showroom(
      id: '',
      name: input.name.trim(),
      owner: input.owner.trim(),
      phone: input.phone.trim(),
      city: input.city.trim(),
      notes: input.notes.trim(),
      devices: devices,
      plan: input.plan,
      branches: input.branches,
      features: input.features,
      licenseId: licenseId,
      validUntil: until,
      disabled: false,
      lastToken: token,
      createdAt: now,
      updatedAt: now,
      trial: trial,
    );
    final id = await _store.add('showrooms', draft.toDoc());
    final s = Showroom.fromDoc(id, draft.toDoc());
    await _retireLegacy(id, devices);
    await _log(id, 'created', s, amount: amount, note: note);
    if (logPayment) await _logPayment(s, 'new', amount: amount, method: method, tid: tid, note: note);
    return s;
  }

  /// The date a renewal counts from: the current end date while the license
  /// is valid or in grace (late payers get no free days); today once the end
  /// date is past the grace period. A disabled showroom keeps the days it has
  /// already paid for.
  DateTime renewalBase(Showroom s) =>
      LicensePolicy.stateOn(s.validUntil, _today, trial: s.trial).state == LicenseState.readOnly
          ? _today
          : s.validUntil;

  Future<Showroom> renew(String id,
      {required String period,
      int amount = 0,
      String note = '',
      String method = '',
      String tid = '',
      bool logPayment = true}) async {
    final s = await _require(id);
    final until = parseUntil(period, renewalBase(s));
    final token = await _signAndPublish(
      name: s.name,
      devices: s.devices,
      plan: s.plan,
      branches: s.branches,
      features: s.features,
      licenseId: s.licenseId,
      validUntil: until,
    );
    final updated = _copy(s, validUntil: until, disabled: false, lastToken: token, trial: false);
    await _store.set('showrooms/$id', updated.toDoc());
    await _log(id, 'renewed', updated, amount: amount, note: note);
    if (logPayment) {
      await _logPayment(updated, !until.isBefore(LicenseData.lifetimeUntil) ? 'lifetime' : 'renewal',
          amount: amount, method: method, tid: tid, note: note);
    }
    return updated;
  }

  /// Saves edits. PCs, plan, branches, features or name changes re-issue the
  /// license with the same end date; removed PCs lose their online license.
  Future<Showroom> update(String id, ShowroomInput input, {String note = ''}) async {
    final s = await _require(id);
    final devices = _cleanDevices(input.devices);
    await _validate(input, devices, selfId: id);
    for (final removed in s.devices.where((d) => !devices.contains(d))) {
      await _store.delete('licenses/$removed');
    }
    final token = await _signAndPublish(
      name: input.name,
      devices: devices,
      plan: input.plan,
      branches: input.branches,
      features: input.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      suspended: s.disabled,
      trial: s.trial,
    );
    final updated = Showroom(
      id: id,
      name: input.name.trim(),
      owner: input.owner.trim(),
      phone: input.phone.trim(),
      city: input.city.trim(),
      notes: input.notes.trim(),
      devices: devices,
      plan: input.plan,
      branches: input.branches,
      features: input.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      disabled: s.disabled,
      lastToken: token,
      createdAt: s.createdAt,
      updatedAt: _clock().toUtc(),
      trial: s.trial,
    );
    await _store.set('showrooms/$id', updated.toDoc());
    await _retireLegacy(id, devices);
    await _log(id, 'edited', updated, note: note);
    return updated;
  }

  /// Moves the license from PC [fromPc] to [toPc] (a new or repaired PC):
  /// the same plan and end date are signed for the new PC, and the old PC
  /// gets a suspended copy, so it turns read-only at its next online check.
  /// Logged as `moved` in the history ([movesInLastYear] counts them).
  Future<Showroom> move(String id, {required String fromPc, required String toPc, String note = ''}) async {
    final s = await _require(id);
    final from = LicenseData.normalizeDevice(fromPc);
    final to = LicenseData.normalizeDevice(toPc);
    if (!s.devices.contains(from)) throw ArgumentError('PC $from is not one of ${s.name}\'s PCs.');
    if (to.isEmpty) throw ArgumentError('Enter the new PC ID.');
    if (to == from) throw ArgumentError('The new PC ID is the same as the old one.');
    if (s.devices.contains(to)) throw ArgumentError('PC $to is already one of ${s.name}\'s PCs.');
    final devices = [for (final d in s.devices) d == from ? to : d];
    await _validate(
        ShowroomInput(name: s.name, devices: devices, plan: s.plan, branches: s.branches), devices,
        selfId: id);
    final token = await _signAndPublish(
      name: s.name,
      devices: devices,
      plan: s.plan,
      branches: s.branches,
      features: s.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      suspended: s.disabled,
      trial: s.trial,
    );
    // The old PC: a suspended copy replaces the license it has stored.
    await _signAndPublish(
      name: s.name,
      devices: [from],
      plan: s.plan,
      branches: s.branches,
      features: s.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      suspended: true,
      trial: s.trial,
    );
    final updated = Showroom(
      id: id,
      name: s.name,
      owner: s.owner,
      phone: s.phone,
      city: s.city,
      notes: s.notes,
      devices: devices,
      plan: s.plan,
      branches: s.branches,
      features: s.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      disabled: s.disabled,
      lastToken: token,
      createdAt: s.createdAt,
      updatedAt: _clock().toUtc(),
      trial: s.trial,
    );
    await _store.set('showrooms/$id', updated.toDoc());
    await _retireLegacy(id, devices);
    await _log(id, 'moved', updated,
        note: 'PC $from → $to${note.trim().isEmpty ? '' : '. ${note.trim()}'}');
    return updated;
  }

  /// How many times the license was moved in the 365 days before today.
  int movesInLastYear(List<HistoryEntry> history) {
    final since = _clock().toUtc().subtract(const Duration(days: 365));
    return history.where((h) => h.action == 'moved' && h.at.isAfter(since)).length;
  }

  /// Suspends the license now: publishes it again with `suspended`, keeping
  /// the real end date, so the client app turns read-only at its next online
  /// check. A PC that stays offline keeps its old license until it expires.
  Future<Showroom> disable(String id, {String note = ''}) async {
    final s = await _require(id);
    final token = await _signAndPublish(
      name: s.name,
      devices: s.devices,
      plan: s.plan,
      branches: s.branches,
      features: s.features,
      licenseId: s.licenseId,
      validUntil: s.validUntil,
      suspended: true,
      trial: s.trial,
    );
    final updated = _copy(s, validUntil: s.validUntil, disabled: true, lastToken: token);
    await _store.set('showrooms/$id', updated.toDoc());
    await _log(id, 'disabled', updated, note: note);
    return updated;
  }

  /// Removes the showroom, its history and the online licenses of its PCs.
  /// A PC keeps the license it already stored until that expires; use
  /// [disable] first to end it sooner. Old PCs from `allowed_devices` show
  /// up again in [legacyDevices].
  Future<void> delete(String id) async {
    final s = await _require(id);
    for (final device in s.devices) {
      await _store.delete('licenses/$device');
    }
    for (final h in await _store.list('showrooms/$id/history')) {
      await _store.delete('showrooms/$id/history/${h.id}');
    }
    await _store.delete('showrooms/$id');
  }

  Future<Showroom> _require(String id) async =>
      await get(id) ?? (throw ArgumentError('Showroom $id not found.'));

  Showroom _copy(Showroom s,
          {required DateTime validUntil, required bool disabled, required String lastToken, bool? trial}) =>
      Showroom(
        id: s.id,
        name: s.name,
        owner: s.owner,
        phone: s.phone,
        city: s.city,
        notes: s.notes,
        devices: s.devices,
        plan: s.plan,
        branches: s.branches,
        features: s.features,
        licenseId: s.licenseId,
        validUntil: validUntil,
        disabled: disabled,
        lastToken: lastToken,
        createdAt: s.createdAt,
        updatedAt: _clock().toUtc(),
        trial: trial ?? s.trial,
      );
}

/// `0300-1234567` / `+92 300 1234567` → `923001234567`; null when empty.
String? whatsAppNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return null;
  if (digits.startsWith('0') && digits.length == 11) return '92${digits.substring(1)}';
  return digits;
}

String renewalMessage(Showroom s) {
  final greeting = s.owner.isEmpty ? 'Assalam o Alaikum' : 'Assalam o Alaikum ${s.owner}';
  return '$greeting,\n\n'
      'Aap ka Showroom Pulse license ${formatDisplayDate(s.validUntil)} tak renew ho gaya hai.\n'
      'Agar PC internet par hai to license khud update ho jayega (Settings → License → Check online now).\n'
      'Internet na ho to Settings → License → "Enter code or import file" mein ye code paste karein:\n\n'
      '${s.lastToken}';
}

/// The follow-up message for a trial that ends in [daysLeft] days.
String trialFollowUpMessage(Showroom s, int daysLeft) {
  final greeting = s.owner.isEmpty ? 'Assalam o Alaikum' : 'Assalam o Alaikum ${s.owner}';
  final when = daysLeft == 0 ? 'aaj khatam ho raha hai' : '${formatDisplayDate(s.validUntil)} ko khatam ho raha hai ($daysLeft din baqi)';
  final pc = s.devices.isEmpty ? '' : s.devices.first;
  return '$greeting,\n\n'
      'Aap ka Showroom Pulse free trial $when. Trial ke baad app read-only ho jayega: '
      'data dekh sakte hain lekin naya record nahi bana sakte.\n'
      'Extend ya Lifetime ke liye yahan request bhejein (PC ID pehle se bhara hai):\n'
      'https://showroompulse.web.app/contact/?pc=${Uri.encodeQueryComponent(pc)}&topic=lifetime';
}

/// WhatsApp with [trialFollowUpMessage], or null when there is no phone.
Uri? trialFollowUpUrl(Showroom s, int daysLeft) {
  final number = whatsAppNumber(s.phone);
  if (number == null) return null;
  return Uri.https('wa.me', '/$number', {'text': trialFollowUpMessage(s, daysLeft)});
}

/// Opens WhatsApp with the renewal message, or null when there is no phone.
Uri? whatsAppUrl(Showroom s) {
  final number = whatsAppNumber(s.phone);
  if (number == null) return null;
  return Uri.https('wa.me', '/$number', {'text': renewalMessage(s)});
}
// Authored by: Moazzam Samoo
