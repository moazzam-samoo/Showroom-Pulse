import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/features/auth/data/auth_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late AuthService auth;

  setUp(() async {
    env = await TestEnv.create();
    auth = await AuthService().init();
  });
  tearDown(() => env.dispose());

  Future<LoginResult> login(String u, String p, {bool keep = false}) =>
      auth.login(username: u, password: p, keepLoggedIn: keep);

  group('passwords', () {
    test('are stored salted: same password gives different hashes', () async {
      await auth.createUser(username: 'a', password: 'secret', displayName: 'A');
      await auth.createUser(username: 'b', password: 'secret', displayName: 'B');
      final users = await env.isar.users.where().findAll();
      expect(users[0].passwordHash, isNot(users[1].passwordHash));
      expect(users[0].passwordHash, isNot(contains('secret')));
    });

    test('legacy unsalted SHA-256 hashes still log in and get upgraded', () async {
      final legacy = User()
        ..username = 'old'
        ..displayName = 'Old'
        ..passwordHash = auth.legacyHash('pw123');
      await env.isar.writeTxn(() => env.isar.users.put(legacy));

      final r = await login('old', 'pw123');

      expect(r.success, isTrue);
      final stored = (await env.isar.users.get(legacy.id))!.passwordHash;
      expect(stored, isNot(auth.legacyHash('pw123')));
      expect((await login('old', 'pw123')).success, isTrue);
    });

    test('new hashes use PBKDF2 (v3) with a stored iteration count (review #11)', () {
      final h = auth.hashPassword('secret');
      final parts = h.split('\$');
      expect(parts[0], 'v3');
      expect(int.parse(parts[1]), greaterThanOrEqualTo(AuthService.pbkdf2Iterations));
      expect(auth.verifyPassword('secret', h), isTrue);
      expect(auth.verifyPassword('Secret', h), isFalse);
    });

    test('v2 single-SHA-256 hashes still log in and are upgraded to v3', () async {
      // v2 = sha256(salt + password)
      const salt = 'abc';
      final v2 = 'v2\$$salt\$${auth.legacyHash('${salt}pw123')}';
      final u = User()
        ..username = 'mid'
        ..displayName = 'Mid'
        ..passwordHash = v2;
      await env.isar.writeTxn(() => env.isar.users.put(u));

      expect((await login('mid', 'pw123')).success, isTrue);
      expect((await env.isar.users.get(u.id))!.passwordHash, startsWith('v3\$'));
      expect((await login('mid', 'pw123')).success, isTrue);
    });
  });

  group('login', () {
    test('succeeds with the right password, case-insensitive username', () async {
      await auth.createUser(username: 'Admin', password: 'pw', displayName: 'A');
      expect((await login('ADMIN', 'pw')).success, isTrue);
      expect(auth.currentUser.value?.username, 'admin');
    });

    test('unknown user and wrong password give the same message', () async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      final unknown = await login('nobody', 'pw');
      final wrong = await login('admin', 'nope');
      expect(unknown.success, isFalse);
      expect(unknown.errorMessage, wrong.errorMessage);
    });

    test('locks the account for a while after 5 failed attempts', () async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      for (var i = 0; i < 5; i++) {
        await login('admin', 'bad');
      }
      final r = await login('admin', 'pw');
      expect(r.success, isFalse);
      expect(r.errorMessage, contains('Too many'));
    });

    test('the lockout survives an app restart (review #11)', () async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      for (var i = 0; i < 5; i++) {
        await login('admin', 'bad');
      }
      final restarted = await AuthService().init();
      final r = await restarted.login(username: 'admin', password: 'pw', keepLoggedIn: false);
      expect(r.success, isFalse);
      expect(r.errorMessage, contains('Too many'));
    });

    test('failed attempts before a restart still count after it', () async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      for (var i = 0; i < 4; i++) {
        await login('admin', 'bad');
      }
      final restarted = await AuthService().init();
      await restarted.login(username: 'admin', password: 'bad', keepLoggedIn: false);
      final r = await restarted.login(username: 'admin', password: 'pw', keepLoggedIn: false);
      expect(r.errorMessage, contains('Too many'));
    });

    test('keep-me-logged-in restores the session', () async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      await login('admin', 'pw', keep: true);
      final fresh = await AuthService().init();
      expect(await fresh.checkSavedSession(), isTrue);
      await fresh.logout();
      expect(await (await AuthService().init()).checkSavedSession(), isFalse);
    });
  });

  group('updateCredentials', () {
    setUp(() async {
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      await auth.createUser(username: 'taken', password: 'x', displayName: 'T');
      await login('admin', 'pw');
    });

    test('requires the current password', () async {
      final r = await auth.updateCredentials(currentPassword: 'wrong', newPassword: 'new');
      expect(r, isFalse);
      expect((await login('admin', 'pw')).success, isTrue);
    });

    test('changes the password when the current one is right', () async {
      expect(await auth.updateCredentials(currentPassword: 'pw', newPassword: 'new'), isTrue);
      expect((await login('admin', 'new')).success, isTrue);
    });

    test('refuses a username that belongs to someone else', () async {
      final r = await auth.updateCredentials(currentPassword: 'pw', newUsername: 'taken');
      expect(r, isFalse);
      expect(auth.currentUser.value?.username, 'admin');
    });
  });

  test('ensureDefaultUser creates admin only on an empty DB', () async {
    expect(await auth.ensureDefaultUser(), isTrue);
    expect(await auth.ensureDefaultUser(), isFalse);
    expect((await login('admin', 'admin123')).success, isTrue);
  });
}
