/// What a license allows. `online` turns on cloud sync and branches (R1+).
enum LicensePlan { offline, online }

/// The signed content of a license.
class LicenseData {
  const LicenseData({
    required this.licenseId,
    required this.showroom,
    required this.devices,
    required this.plan,
    required this.branches,
    required this.features,
    required this.issuedAt,
    required this.validUntil,
    this.suspended = false,
    this.trial = false,
  });

  static const formatVersion = 1;

  final String licenseId;

  /// Showroom name shown in Settings → License.
  final String showroom;

  /// Motherboard UUIDs of the PCs this license covers (upper case).
  final List<String> devices;
  final LicensePlan plan;

  /// Number of branches the plan allows.
  final int branches;

  /// Extra features made for this client (feature keys).
  final List<String> features;

  /// Calendar date the license was issued.
  final DateTime issuedAt;

  /// Last calendar day the license is valid (inclusive).
  final DateTime validUntil;

  /// The end date of a Lifetime license (License Manager → Lifetime).
  static final lifetimeUntil = DateTime.utc(2099, 12, 31);

  /// A one-time (Lifetime) license: offline plan running to [lifetimeUntil].
  /// A trial or a fixed period with the offline plan is not Lifetime.
  bool get isLifetime => plan == LicensePlan.offline && !validUntil.isBefore(lifetimeUntil);

  /// Switched off by the provider (License Manager → Disable): read-only at
  /// once, while [validUntil] keeps the date the client paid for.
  final bool suspended;

  /// A free trial: read-only the day after [validUntil], with no grace days
  /// (owner decision 2026-12-09). Paid licenses keep [LicensePolicy.graceDays].
  final bool trial;

  static String normalizeDevice(String id) =>
      id.replaceAll(RegExp(r'\s'), '').toUpperCase();

  bool coversDevice(String deviceId) =>
      devices.map(normalizeDevice).contains(normalizeDevice(deviceId));

  bool hasFeature(String key) => features.contains(key);

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _parseDate(Object? value, String field) {
    if (value is! String ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
      throw LicenseException('The license has no valid "$field" date.');
    }
    final p = value.split('-').map(int.parse).toList();
    return DateTime.utc(p[0], p[1], p[2]);
  }

  Map<String, Object> toJson() => {
        'v': formatVersion,
        'id': licenseId,
        'showroom': showroom,
        'devices': devices.map(normalizeDevice).toList(),
        'plan': plan.name,
        'branches': branches,
        'features': features,
        'issued': _date(issuedAt),
        'until': _date(validUntil),
        // Only written when set, so normal licenses keep the same format.
        if (suspended) 'suspended': true,
        if (trial) 'trial': true,
      };

  static LicenseData fromJson(Map<String, Object?> json) {
    if (json['v'] != formatVersion) {
      throw const LicenseException(
          'This license was made for a newer version of Showroom Pulse. Update the app.');
    }
    String text(String k) {
      final v = json[k];
      if (v is! String || v.isEmpty) {
        throw LicenseException('The license has no "$k".');
      }
      return v;
    }

    List<String> list(String k) {
      final v = json[k];
      if (v is! List || v.any((e) => e is! String)) {
        throw LicenseException('The license has no valid "$k" list.');
      }
      return v.cast<String>();
    }

    final plan = LicensePlan.values
        .where((p) => p.name == json['plan'])
        .firstOrNull;
    final branches = json['branches'];
    if (plan == null || branches is! int || branches < 1) {
      throw const LicenseException('The license plan is not valid.');
    }
    final devices = list('devices');
    if (devices.isEmpty) {
      throw const LicenseException('The license lists no PC.');
    }
    return LicenseData(
      licenseId: text('id'),
      showroom: text('showroom'),
      devices: devices,
      plan: plan,
      branches: branches,
      features: list('features'),
      issuedAt: _parseDate(json['issued'], 'issued'),
      validUntil: _parseDate(json['until'], 'until'),
      suspended: json['suspended'] == true,
      trial: json['trial'] == true,
    );
  }
}

/// A license that cannot be read or trusted. [message] is shown to the user.
class LicenseException implements Exception {
  const LicenseException(this.message);
  final String message;
  @override
  String toString() => message;
}
// Authored by: Moazzam Samoo
