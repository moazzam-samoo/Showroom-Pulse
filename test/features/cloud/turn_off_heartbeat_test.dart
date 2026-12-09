import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/workspace_status.dart';

import 'status_writer_fake.dart';

/// Plan Task 1b: Turn off Cloud tells the phone (`pcCloudOn: false`)
/// before this PC signs out, while the login can still write.
void main() {
  late FakeStatusWriter writer;
  late List<String> steps;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    writer = FakeStatusWriter()..onStatus = () => steps.add('cloud off');
    steps = [];
  });

  Future<void> signOut() async => steps.add('sign out');

  test('Turn off writes pcCloudOn false before signing out', () async {
    await WorkspaceStatus.turnOff(WorkspaceStatus(writer), 'ws-1', signOut);
    expect(steps, ['cloud off', 'sign out']);
    expect(writer.statuses, [('ws-1', false, null)]);
  });

  test('a failed write still signs out', () async {
    writer.failStatus = const SocketException('down');
    await WorkspaceStatus.turnOff(WorkspaceStatus(writer), 'ws-1', signOut);
    expect(steps, ['cloud off', 'sign out']);
  });

  test('not online on this PC: only signs out', () async {
    await WorkspaceStatus.turnOff(WorkspaceStatus(writer), null, signOut);
    expect(steps, ['sign out']);
  });

  test('Turn on writes pcCloudOn true immediately', () async {
    await WorkspaceStatus.turnOn(WorkspaceStatus(writer), 'ws-1');
    expect(writer.statuses, [('ws-1', true, null)]);
  });

  test('Turn on swallows status write failure without throwing', () async {
    writer.failStatus = const SocketException('down');
    await WorkspaceStatus.turnOn(WorkspaceStatus(writer), 'ws-1');
    expect(writer.statuses, isEmpty);
  });

  test('Turn on with null workspace does nothing', () async {
    await WorkspaceStatus.turnOn(WorkspaceStatus(writer), null);
    expect(writer.statuses, isEmpty);
  });
}
// Authored by: Moazzam Samoo
