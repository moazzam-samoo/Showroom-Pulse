import 'license_data.dart';
import 'license_token.dart';

enum LicenseState {
  /// No signed license is installed.
  none,

  /// The code is not genuine, was changed, or cannot be read.
  invalid,

  /// Genuine, but made for another PC.
  wrongDevice,

  /// More than [LicensePolicy.warnDays] days left.
  active,

  /// [LicensePolicy.warnDays] days or less left: show a warning.
  expiringSoon,

  /// Expired less than [LicensePolicy.graceDays] days ago: still writable.
  grace,

  /// Grace is over: data can be viewed and exported, not changed.
  readOnly,
}

/// The result of checking a license on this PC at a moment in time.
class LicenseCheck {
  const LicenseCheck(this.state,
      {this.data,
      this.daysLeft = 0,
      this.graceDaysLeft = 0,
      this.message = '',
      this.clockMovedBack = false});

  final LicenseState state;
  final LicenseData? data;

  /// Days until the last valid day (0 on that day, negative after it).
  final int daysLeft;

  /// Days of grace left, counting today (only in [LicenseState.grace]).
  final int graceDaysLeft;

  /// Why a license was refused.
  final String message;

  /// The PC clock is earlier than a time the app has already seen.
  final bool clockMovedBack;

  /// The app may open (possibly read-only).
  bool get allowsUse => data != null && state.index >= LicenseState.active.index;

  /// Records may be added or changed.
  bool get allowsWrites => allowsUse && state != LicenseState.readOnly;

  /// Last day before the app turns read-only.
  DateTime? get graceEndsOn => data == null
      ? null
      : data!.trial
          ? data!.validUntil
          : data!.validUntil.add(const Duration(days: LicensePolicy.graceDays));
}

class LicensePolicy {
  LicensePolicy._();

  static const warnDays = 15;
  static const graceDays = 15;

  /// Checks [token] for [deviceId] at [now]. [lastSeen] is the latest time
  /// the app has seen before; the clock is never trusted to go backwards.
  static LicenseCheck evaluate({
    required String? token,
    required String publicKey,
    required String deviceId,
    required DateTime now,
    DateTime? lastSeen,
  }) {
    if (token == null || token.trim().isEmpty) {
      return const LicenseCheck(LicenseState.none);
    }
    final LicenseData data;
    try {
      data = LicenseToken.verify(token, publicKey);
    } on LicenseException catch (e) {
      return LicenseCheck(LicenseState.invalid, message: e.message);
    }
    if (!data.coversDevice(deviceId)) {
      return LicenseCheck(LicenseState.wrongDevice,
          data: data,
          message: 'This license is for another PC (${data.showroom}).');
    }
    final moved =
        lastSeen != null && lastSeen.difference(now) > const Duration(days: 1);
    final effective =
        lastSeen != null && lastSeen.isAfter(now) ? lastSeen : now;
    final dates = stateOn(data.validUntil, effective, trial: data.trial);
    return LicenseCheck(data.suspended ? LicenseState.readOnly : dates.state,
        data: data,
        daysLeft: dates.daysLeft,
        graceDaysLeft: dates.graceDaysLeft,
        clockMovedBack: moved);
  }

  /// State of a license whose last valid day is [validUntil], on the
  /// calendar day of [now]. Used where only the date is known (admin tools).
  /// A [trial] has no grace: read-only the day after [validUntil].
  static ({LicenseState state, int daysLeft, int graceDaysLeft}) stateOn(
      DateTime validUntil, DateTime now, {bool trial = false}) {
    final today = DateTime.utc(now.year, now.month, now.day);
    final until = DateTime.utc(validUntil.year, validUntil.month, validUntil.day);
    final daysLeft = until.difference(today).inDays;
    if (daysLeft > warnDays) {
      return (state: LicenseState.active, daysLeft: daysLeft, graceDaysLeft: 0);
    }
    if (daysLeft >= 0) {
      return (state: LicenseState.expiringSoon, daysLeft: daysLeft, graceDaysLeft: 0);
    }
    if (!trial && -daysLeft <= graceDays) {
      return (
        state: LicenseState.grace,
        daysLeft: daysLeft,
        graceDaysLeft: graceDays + 1 + daysLeft,
      );
    }
    return (state: LicenseState.readOnly, daysLeft: daysLeft, graceDaysLeft: 0);
  }
}
// Authored by: Moazzam Samoo
