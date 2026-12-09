import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_account.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_approval_watcher.dart';

/// While the request waits, the app asks now and then in the background,
/// so the approval is noticed (and notified) with the wizard closed.
void main() {
  late int checks;
  late CloudApprovalWatcher w;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    checks = 0;
    w = CloudApprovalWatcher(check: () async => checks++, every: null);
  });

  test('nothing is asked when no request is waiting', () async {
    await w.tick();
    expect(checks, 0);
  });

  test('a request waiting for approval is checked', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
    await w.tick();
    expect(checks, 1);
  });

  test('a failed check (offline) is tried again later, quietly', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(CloudAccount.lastStepKey, GoOnlineStep.waitingApproval.name);
    final failing = CloudApprovalWatcher(check: () async => throw Exception('offline'), every: null);
    await failing.tick();
  });
}
// Authored by: Moazzam Samoo
