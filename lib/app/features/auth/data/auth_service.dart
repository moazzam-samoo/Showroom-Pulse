import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';

/// AuthService - Handles user authentication and session management
///
/// Passwords are stored as `v3$<iterations>$<salt>$<PBKDF2-HMAC-SHA256>`
/// with a random per-user salt. Older formats (`v2$salt$sha256(salt+pw)` and
/// unsalted SHA-256) are still accepted and are upgraded to v3 on the next
/// successful login.
///
/// Failed attempts and the lockout end are kept in SharedPreferences, so
/// restarting the app does not reset them.
class AuthService extends GetxService {
  static const String _sessionKey = 'logged_in_user_id';
  static const String _keepLoggedInKey = 'keep_logged_in';

  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 2);
  static const String invalidCredentialsMessage = 'Invalid username or password';

  /// PBKDF2 work factor for new hashes (stored in each hash, so it can be
  /// raised later without breaking old ones).
  static const int pbkdf2Iterations = 100000;

  static const String _failedAttemptsKey = 'auth_failed_attempts';
  static const String _lockedUntilKey = 'auth_locked_until_ms';

  late SharedPreferences _prefs;

  // Current logged-in user
  final Rx<User?> currentUser = Rx<User?>(null);

  // Observable for login state
  bool get isLoggedIn => currentUser.value != null;

  /// Re-authenticates a sensitive action using the same lockout as login.
  Future<String?> reauthenticate(String password) async {
    final user = currentUser.value;
    if (user == null || !user.isActive || password.isEmpty) return null;
    if (_lockedUntil?.isAfter(DateTime.now()) == true) return null;
    final stored = await _isar.users.get(user.id);
    if (stored == null || !stored.isActive ||
        !await verifyPasswordAsync(password, stored.passwordHash)) {
      await _recordFailure();
      return null;
    }
    if (!identical(currentUser.value, user)) return null;
    await _resetFailures();
    return stored.username;
  }

  int get _failedAttempts => _prefs.getInt(_failedAttemptsKey) ?? 0;
  DateTime? get _lockedUntil {
    final ms = _prefs.getInt(_lockedUntilKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  Future<void> _recordFailure() async {
    final n = _failedAttempts + 1;
    if (n >= maxFailedAttempts) {
      await _prefs.setInt(_lockedUntilKey, DateTime.now().add(lockoutDuration).millisecondsSinceEpoch);
      await _prefs.setInt(_failedAttemptsKey, 0);
    } else {
      await _prefs.setInt(_failedAttemptsKey, n);
    }
  }

  Future<void> _resetFailures() async {
    await _prefs.remove(_failedAttemptsKey);
    await _prefs.remove(_lockedUntilKey);
  }

  /// Initialize the AuthService
  Future<AuthService> init() async {
    _prefs = await SharedPreferences.getInstance();
    return this;
  }

  Isar get _isar => Get.find<IsarService>().isar;

  /// Unsalted SHA-256 used by older versions.
  String legacyHash(String password) => _legacy(password);
  static String _legacy(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  static String _saltedHash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt$password')).toString();

  /// PBKDF2-HMAC-SHA256, one 32-byte block, as hex.
  static String pbkdf2(String password, String salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    var u = hmac.convert([...utf8.encode(salt), 0, 0, 0, 1]).bytes;
    final out = List<int>.from(u);
    for (var i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Hash a password for storage (PBKDF2, random salt).
  String hashPassword(String password) {
    final rnd = Random.secure();
    final salt = base64Url.encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    return 'v3\$$pbkdf2Iterations\$$salt\$${pbkdf2(password, salt, pbkdf2Iterations)}';
  }

  /// True when [stored] is in an older, weaker format.
  bool _needsUpgrade(String stored) => !stored.startsWith('v3\$');

  /// Checks [password] against a stored hash (v3, v2 or legacy).
  bool verifyPassword(String password, String stored) => verifyHash(password, stored);

  /// Same check off the UI thread (PBKDF2 takes a moment by design).
  Future<bool> verifyPasswordAsync(String password, String stored) =>
      Isolate.run(() => verifyHash(password, stored));

  static bool verifyHash(String password, String stored) {
    final parts = stored.split('\$');
    if (parts[0] == 'v3') {
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations < 1) return false;
      return pbkdf2(password, parts[2], iterations) == parts[3];
    }
    if (parts[0] == 'v2') {
      if (parts.length != 3) return false;
      return _saltedHash(password, parts[1]) == parts[2];
    }
    return _legacy(password) == stored;
  }

  /// Check if there's a saved session (for "Keep me logged in")
  Future<bool> checkSavedSession() async {
    final keepLoggedIn = _prefs.getBool(_keepLoggedInKey) ?? false;
    if (!keepLoggedIn) return false;

    final userId = _prefs.getInt(_sessionKey);
    if (userId == null) return false;

    final user = await _isar.users.get(userId);
    if (user != null && user.isActive) {
      currentUser.value = user;
      return true;
    }

    await clearSession();
    return false;
  }

  /// Login with username and password
  Future<LoginResult> login({
    required String username,
    required String password,
    required bool keepLoggedIn,
  }) async {
    if (username.trim().isEmpty) {
      return LoginResult.failure('Username is required');
    }
    if (password.isEmpty) {
      return LoginResult.failure('Password is required');
    }

    final lockedUntil = _lockedUntil;
    if (lockedUntil != null && DateTime.now().isBefore(lockedUntil)) {
      final secs = lockedUntil.difference(DateTime.now()).inSeconds + 1;
      return LoginResult.failure('Too many failed attempts. Try again in $secs seconds.');
    }

    final user = await _isar.users
        .filter()
        .usernameEqualTo(username.trim().toLowerCase())
        .findFirst();

    // Same message for unknown user and wrong password (no username probing)
    if (user == null || !await verifyPasswordAsync(password, user.passwordHash)) {
      await _recordFailure();
      return LoginResult.failure(invalidCredentialsMessage);
    }

    if (!user.isActive) {
      return LoginResult.failure('Account is deactivated');
    }

    await _resetFailures();

    user.lastLogin = DateTime.now();
    if (_needsUpgrade(user.passwordHash)) {
      user.passwordHash = hashPassword(password); // upgrade to PBKDF2
    }
    await _isar.writeTxn(() async {
      await _isar.users.put(user);
    });

    if (keepLoggedIn) {
      await _prefs.setInt(_sessionKey, user.id);
      await _prefs.setBool(_keepLoggedInKey, true);
    }

    currentUser.value = user;
    return LoginResult.success(user);
  }

  /// Logout current user
  Future<void> logout() async {
    currentUser.value = null;
    await clearSession();
  }

  /// Clear saved session
  Future<void> clearSession() async {
    await _prefs.remove(_sessionKey);
    await _prefs.setBool(_keepLoggedInKey, false);
  }

  /// Create a new user. Returns null if the username already exists.
  Future<User?> createUser({
    required String username,
    required String password,
    required String displayName,
  }) async {
    final existing = await _isar.users
        .filter()
        .usernameEqualTo(username.trim().toLowerCase())
        .findFirst();

    if (existing != null) {
      return null;
    }

    final user = User()
      ..username = username.trim().toLowerCase()
      ..passwordHash = hashPassword(password)
      ..displayName = displayName
      ..isActive = true
      ..dateCreated = DateTime.now();

    await _isar.writeTxn(() async {
      await _isar.users.put(user);
    });

    return user;
  }

  /// Update the current user's username and/or password.
  ///
  /// Returns false when no user is logged in, [currentPassword] is wrong, or
  /// the new username belongs to another user.
  Future<bool> updateCredentials({
    required String? currentPassword,
    String? newUsername,
    String? newPassword,
  }) async {
    final user = currentUser.value;
    if (user == null) return false;
    if (currentPassword == null || !await verifyPasswordAsync(currentPassword, user.passwordHash)) {
      return false;
    }

    final wantedName = newUsername?.trim().toLowerCase();
    if (wantedName != null && wantedName.isNotEmpty && wantedName != user.username) {
      final clash = await _isar.users.filter().usernameEqualTo(wantedName).findFirst();
      if (clash != null) return false;
    }

    await _isar.writeTxn(() async {
      if (wantedName != null && wantedName.isNotEmpty) {
        user.username = wantedName;
      }
      if (newPassword != null && newPassword.isNotEmpty) {
        user.passwordHash = hashPassword(newPassword);
      }
      await _isar.users.put(user);
    });

    currentUser.refresh(); // Notify listeners
    return true;
  }

  /// Check if any users exist
  Future<bool> hasUsers() async {
    final count = await _isar.users.count();
    return count > 0;
  }

  /// Create default admin user if no users exist.
  /// Returns true if a new default user was created (indicates a fresh database).
  Future<bool> ensureDefaultUser() async {
    final hasExisting = await hasUsers();
    if (!hasExisting) {
      await createUser(
        username: 'admin',
        password: 'admin123',
        displayName: 'Administrator',
      );
      return true;
    }
    return false;
  }
}

/// Login result class
class LoginResult {
  final bool success;
  final User? user;
  final String? errorMessage;

  LoginResult._({
    required this.success,
    this.user,
    this.errorMessage,
  });

  factory LoginResult.success(User user) => LoginResult._(
    success: true,
    user: user,
  );

  factory LoginResult.failure(String message) => LoginResult._(
    success: false,
    errorMessage: message,
  );
}

// Authored by: Moazzam Samoo
