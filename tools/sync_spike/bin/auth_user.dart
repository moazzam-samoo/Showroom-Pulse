import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:googleapis_auth/auth_io.dart';
import 'package:sync_spike/auth_admin.dart';
import 'package:sync_spike/live.dart';

/// Q7 helper: a temporary Firebase Auth test user for tools/auth_spike.
///   dart run bin/auth_user.dart create   prints email, password and the test command
///   dart run bin/auth_user.dart delete   removes it again
/// The uid is kept in %USERPROFILE%\.showroom_pulse\auth_spike_user.json.
Future<void> main(List<String> args) async {
  final json = jsonDecode(await LiveRun.serviceAccount.readAsString()) as Map<String, dynamic>;
  final client = await clientViaServiceAccount(
      ServiceAccountCredentials.fromJson(json), const ['https://www.googleapis.com/auth/cloud-platform']);
  final admin = AuthAdmin(client, projectId: json['project_id'] as String);
  final state = File('${Platform.environment['USERPROFILE']}/.showroom_pulse/auth_spike_user.json');
  try {
    switch (args.firstOrNull) {
      case 'create':
        final rnd = Random.secure();
        final email = 'auth-spike-${DateTime.now().millisecondsSinceEpoch}@showroompulse.test';
        final password = List.generate(20, (_) => 'abcdefghjkmnpqrstuvwxyz23456789'[rnd.nextInt(31)]).join();
        final uid = await admin.createUser(email, password);
        await admin.setClaims(
            uid, const SyncClaims(ws: 'ws-auth-spike', branch: 'SDR', role: SyncRole.authority, device: 'PC-A'));
        await state.writeAsString(jsonEncode({'uid': uid, 'email': email}));
        print('Created $email (uid $uid)');
        print('--dart-define=EMAIL=$email --dart-define=PASSWORD=$password');
      case 'delete':
        if (!state.existsSync()) {
          print('No test user to delete.');
          return;
        }
        final uid = (jsonDecode(await state.readAsString()) as Map)['uid'] as String;
        await admin.deleteUser(uid);
        await state.delete();
        print('Deleted test user $uid');
      default:
        print('Usage: dart run bin/auth_user.dart create|delete');
        exitCode = 64;
    }
  } on AuthAdminException catch (e) {
    stderr.writeln(e);
    exitCode = 1;
  } finally {
    client.close();
  }
}
// Authored by: Moazzam Samoo
