import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// The app's "now": Pakistan wall time (the showroom's business time zone),
/// corrected by the server clock.
///
/// Every date the PC publishes is a Pakistan wall time without a zone
/// (`2026-12-31T23:30:00.000`). The phone keeps such times as plain
/// `DateTime`s with the same fields, so "today" and "this month" are the
/// PC's days whatever zone the phone is set to.
abstract interface class AppClock {
  /// Pakistan wall time now.
  DateTime now();

  /// The server's time (the `Date` header of a Firestore reply), so a phone
  /// whose clock is wrong still gets the right "today".
  void serverDate(DateTime utc);

  /// The fixed business clock of the sample data and Demo:
  /// 10 Dec 2026, 4:12 pm.
  static const AppClock fixture = FixedClock.of(2026, 12, 10, 16, 12);
}

extension AppClockDays on AppClock {
  DateTime today() {
    final n = now();
    return DateTime(n.year, n.month, n.day);
  }
}

/// The real clock.
class SystemClock implements AppClock {
  SystemClock({DateTime Function()? utcNow}) : _utcNow = utcNow ?? (() => DateTime.now().toUtc());

  final DateTime Function() _utcNow;
  Duration _offset = Duration.zero;

  @override
  DateTime now() => BusinessTime.wallTime(_utcNow().add(_offset));

  @override
  void serverDate(DateTime utc) => _offset = utc.toUtc().difference(_utcNow());
}

/// A clock that always says the same time (tests, previews, Demo).
class FixedClock implements AppClock {
  const FixedClock.of(this.year, this.month, this.day, [this.hour = 0, this.minute = 0]);

  factory FixedClock(DateTime at) => FixedClock.of(at.year, at.month, at.day, at.hour, at.minute);

  final int year, month, day, hour, minute;

  @override
  DateTime now() => DateTime(year, month, day, hour, minute);

  @override
  void serverDate(DateTime utc) {}
}

/// Pakistan time for the phone.
abstract final class BusinessTime {
  static tz.Location? _karachi;

  static tz.Location get _zone {
    final z = _karachi;
    if (z != null) return z;
    tz_data.initializeTimeZones();
    return _karachi = tz.getLocation('Asia/Karachi');
  }

  /// [utc] as a Pakistan wall time (a plain `DateTime` with those fields).
  static DateTime wallTime(DateTime utc) {
    final t = tz.TZDateTime.from(utc.toUtc(), _zone);
    return DateTime(t.year, t.month, t.day, t.hour, t.minute, t.second, t.millisecond, t.microsecond);
  }

  /// A date from a record: the PC's zone-less text is already Pakistan wall
  /// time; a UTC time (ending in Z or an offset) is converted. Null for
  /// anything that is not a date.
  static DateTime? parse(Object? value) {
    if (value is DateTime) return value.isUtc ? wallTime(value) : value;
    if (value is! String || value.isEmpty) return null;
    final d = DateTime.tryParse(value);
    if (d == null) return null;
    return d.isUtc ? wallTime(d) : d;
  }
}
// Authored by: Moazzam Samoo
