import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/firebase/firebase_bootstrap.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/state/app_state_scope.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  Future<void> pumpStartedApp(WidgetTester tester, bool ready) async {
    await tester.pumpWidget(
      ShowroomPulseApp(
        firebaseReady: ready,
        splashDelay: const Duration(milliseconds: 100),
      ),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pumpAndSettle();
  }

  testWidgets('app starts at Welcome with Firebase faked', (tester) async {
    var calls = 0;
    final ready = await FirebaseBootstrap.run(() async => calls++);

    expect(ready, isTrue);
    expect(calls, 1);

    await pumpStartedApp(tester, ready);

    expect(find.text('Enter Pairing Code'), findsOneWidget);
    expect(find.text('View Demo'), findsOneWidget);
    final controller =
        AppStateScope.of(tester.element(find.text('View Demo')));
    expect(controller.firebaseReady, isTrue);
  });

  testWidgets('a failed Firebase start still opens Welcome and Demo',
      (tester) async {
    final ready = await FirebaseBootstrap.run(
      () async => throw StateError('no network at first start'),
    );

    expect(ready, isFalse);

    await pumpStartedApp(tester, ready);

    expect(find.text('Enter Pairing Code'), findsOneWidget);
    final controller =
        AppStateScope.of(tester.element(find.text('View Demo')));
    expect(controller.firebaseReady, isFalse);

    await tester.tap(find.text('View Demo'));
    await tester.pumpAndSettle();
    expect(find.text('Start Demo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('production starts with an empty owner and allows fixtures only in Demo', () async {
    final controller = MockAppController(firebaseReady: false, useOwnerFixtures: false);
    addTearDown(controller.dispose);
    expect(controller.currentWorkspace.dataset.bikes, isEmpty);
    expect(controller.currentWorkspace.cachedDocsMb, 0);
    expect(await controller.deviceModel(), 'My phone');
    expect(controller.signIn(SampleFixtures.ownerEmail, SampleFixtures.ownerPassword),
        SignInResult.invalidCredentials);
    expect(controller.isOwner, isFalse);
    controller.startDemo();
    expect(controller.currentWorkspace.dataset.bikes, isNotEmpty);
  });
}
// Authored by: Moazzam Samoo
