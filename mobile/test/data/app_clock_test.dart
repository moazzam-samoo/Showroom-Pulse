import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/app_clock.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/home/owner_home_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

import '../helpers/pump_app.dart';

void main() {
  test('a fixed clock gives its own time and ignores the server', () {
    final clock = FixedClock(DateTime(2027, 1, 5, 9, 30));
    clock.serverDate(DateTime.utc(2030));
    expect(clock.now(), DateTime(2027, 1, 5, 9, 30));
    expect(clock.today(), DateTime(2027, 1, 5));
  });

  testWidgets('screens use the injected clock', (tester) async {
    final controller =
        MockAppController(clock: FixedClock(DateTime(2027, 1, 5, 10)));
    controller.startOwnerSession();
    await pumpMobileWidget(tester,
        controller: controller, child: const OwnerHomeScreen());
    await tester.pumpAndSettle();

    expect(find.textContaining('05 Jan 2027'), findsOneWidget);
  });

  test('the owner session comes from the injected WorkspaceSource', () async {
    final sample = SampleFixtures.buildDemoWorkspace();
    final controller = MockAppController(
        owner: FixtureWorkspaceSource(sample), clock: FixedClock(DateTime(2027, 1, 5)));
    await controller.loadOwnerFromSource();
    controller.startOwnerSession();
    expect(controller.currentWorkspace.dataset.workspaceUid, sample.workspaceUid);
    expect(controller.currentWorkspace.dataset.clock.now(), DateTime(2027, 1, 5));
  });
}
// Authored by: Moazzam Samoo
