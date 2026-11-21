import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/core/services/isar_service.dart';

/// AuthService - Handles user authentication and session management
///
/// Passwords are stored as `v2$<salt>$<sha256(salt + password)>` with a random
/// per-user salt. Older unsalted SHA-256 hashes are still accepted and are
/// upgraded on the next successful login.
class AuthService extends GetxService {
  static const String _sessionKey = 'logged_in_user_id';
  static const String _keepLoggedInKey = 'keep_logged_in';

  static const int maxFailedAttempts = 5;
  static const Duration lockoutDuration = Duration(minutes: 2);
  static const String invalidCredentialsMessage = 'Invalid username or password';

  late SharedPreferences _prefs;

  // Current logged-in user
  final Rx<User?> currentUser = Rx<User?>(null);

  // Observable for login state
  bool get isLoggedIn => currentUser.value != null;

  int _failedAttempts = 0;
  DateTime? _lockedUntil;

  /// Initialize the AuthService
  Future<AuthService> init() async {
    _prefs = await SharedPreferences.getInstance();
    return this;
  }

  Isar get _isar => Get.find<IsarService>().isar;

  /// Unsalted SHA-256 used by older versions.
  String legacyHash(String password) =>
      sha256.convert(utf8.encode(password)).toString();

  String _saltedHash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt$password')).toString();

  /// Hash a password for storage (salted).
  String hashPassword(String password) {
    final rnd = Random.secure();
    final salt = base64Url.encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    return 'v2\$$salt\$${_saltedHash(password, salt)}';
  }

  bool _isLegacy(String stored) => !stored.startsWith('v2\$');

  /// Checks [password] against a stored hash (salted or legacy).
  bool verifyPassword(String password, String stored) {
    if (_isLegacy(stored)) return legacyHash(password) == stored;
    final parts = stored.split('\$');
    if (parts.length != 3) return false;
    return _saltedHash(password, parts[1]) == parts[2];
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
    if (user == null || !verifyPassword(password, user.passwordHash)) {
      _failedAttempts++;
      if (_failedAttempts >= maxFailedAttempts) {
        _lockedUntil = DateTime.now().add(lockoutDuration);
        _failedAttempts = 0;
      }
      return LoginResult.failure(invalidCredentialsMessage);
    }

    if (!user.isActive) {
      return LoginResult.failure('Account is deactivated');
    }

    _failedAttempts = 0;
    _lockedUntil = null;

    user.lastLogin = DateTime.now();
    if (_isLegacy(user.passwordHash)) {
      user.passwordHash = hashPassword(password); // upgrade to salted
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
    if (currentPassword == null || !verifyPassword(currentPassword, user.passwordHash)) {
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
