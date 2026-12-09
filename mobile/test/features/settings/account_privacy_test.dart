import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/policy_links.dart';
import 'package:showroom_pulse_mobile/data/workspace_source.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/settings/account_privacy_screen.dart';
import 'package:showroom_pulse_mobile/state/app_state_scope.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets('16 Account & Privacy renders public-only policy from Welcome',
      (tester) async {
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: MockAppController(),
        initialRoute: SpRoutes.privacyPublic,
      ),
    );
    await tester.pump();

    expect(find.text('Account & Privacy'), findsOneWidget);
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Clear saved documents'), findsNothing);
    expect(find.text('Request account deletion'), findsNothing);
    expect(find.textContaining('showroom computer'), findsWidgets);
    expect(find.text('Data on this phone'), findsOneWidget);
    expect(find.textContaining('encrypted'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Online account deletion'), 180);
    expect(find.text('Online account deletion'), findsOneWidget);
  });

  testWidgets('an owner can open the offline policy from the More tab',
      (tester) async {
    final controller = MockAppController(
        owner: FixtureWorkspaceSource(SampleFixtures.buildOwnerWorkspace()));
    addTearDown(controller.dispose);
    await controller.loadOwnerFromSource();
    controller.startOwnerSession();
    await tester.pumpWidget(
        ShowroomPulseApp(controller: controller, initialRoute: SpRoutes.shell));
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    final privacyRow = find.text('Account & Privacy');
    await tester.scrollUntilVisible(privacyRow, 120,
        scrollable: find.descendant(
            of: find.byType(MoreScreen), matching: find.byType(Scrollable)));
    await tester.tap(privacyRow);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Privacy Policy'));
    await tester.tap(find.text('Privacy Policy'));
    await tester.pumpAndSettle();
    expect(find.text('Data on this phone'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Privacy Policy'), findsOneWidget);
    expect(find.text('Data on this phone'), findsNothing);
    expect(controller.isOwner, isTrue);
  });

  testWidgets(
      '16 Account & Privacy clears cache, handles deletion failure & retry, and preserves ledger',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..startOwnerSession()
      ..setSimulateDeletionFailure(true);
    final initialSalesCount = controller.currentWorkspace.sales.length;

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump();
    final privacyRow = find.text('Account & Privacy');
    await tester.scrollUntilVisible(
      privacyRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(privacyRow);
    await tester.pumpAndSettle();

    expect(find.text('Documents on this phone'), findsOneWidget);
    expect(find.text('Saved documents'), findsOneWidget);
    expect(find.text('12.4 MB'), findsOneWidget);

    // Clear saved documents with confirmation
    await tester.tap(find.text('Clear saved documents'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Clear Documents'));
    await tester.pumpAndSettle();

    expect(controller.currentWorkspace.cachedDocsMb, 0);
    expect(find.text('0.0 MB'), findsOneWidget);
    expect(controller.currentWorkspace.sales.length, initialSalesCount);

    // Let cache-cleared SnackBar dismiss before continuing
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Simulated deletion failure -> retry -> submitted
    await tester.tap(find.text('Request account deletion'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Confirm Request'));
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump();

    expect(find.textContaining('The practice request failed'), findsOneWidget);
    expect(find.text('Retry Request'), findsOneWidget);

    controller.setSimulateDeletionFailure(false);
    await tester.tap(find.text('Retry Request'));
    await tester.pump(const Duration(milliseconds: 140));
    await tester.pump();

    expect(
      find.textContaining('Account deletion example complete'),
      findsOneWidget,
    );
    expect(controller.currentWorkspace.sales.length, initialSalesCount);
  });

  testWidgets(
      '16 Account & Privacy handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: MockAppController(),
          initialRoute: SpRoutes.privacyPublic,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('default policy links point to live showroompulse.web.app HTTPS pages', () {
    expect(
      publicPolicyUri(kPrivacyPageUrl),
      Uri.parse('https://showroompulse.web.app/privacy/'),
    );
    expect(
      publicPolicyUri(kDeletionPageUrl),
      Uri.parse('https://showroompulse.web.app/account-deletion/'),
    );
  });

  testWidgets('live owner Request account deletion launches deletion URL',
      (tester) async {
    final controller = MockAppController(
      owner: FixtureWorkspaceSource(SampleFixtures.buildOwnerWorkspace()),
    );
    addTearDown(controller.dispose);
    await controller.loadOwnerFromSource();
    controller.startOwnerSession();

    final opened = <Uri>[];
    await tester.pumpWidget(
      AppStateScope(
        controller: controller,
        child: MaterialApp(
          home: AccountPrivacyScreen(
            openUrl: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final button = find.text('Request account deletion');
    await tester.scrollUntilVisible(button, 120);
    await tester.tap(button);
    await tester.pumpAndSettle();

    expect(
      opened,
      [Uri.parse('https://showroompulse.web.app/account-deletion/')],
    );
  });

  testWidgets(
      'public-only policy view launches online privacy and deletion URLs',
      (tester) async {
    final opened = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AccountPrivacyScreen(
          publicOnly: true,
          openUrl: (uri) async {
            opened.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final privacyBtn = find.text('Read full Privacy Policy online');
    await tester.scrollUntilVisible(privacyBtn, 160);
    await tester.tap(privacyBtn);
    await tester.pumpAndSettle();

    final deletionBtn = find.text('Request online account deletion');
    await tester.scrollUntilVisible(deletionBtn, 160);
    await tester.tap(deletionBtn);
    await tester.pumpAndSettle();

    expect(opened, [
      Uri.parse('https://showroompulse.web.app/privacy/'),
      Uri.parse('https://showroompulse.web.app/account-deletion/'),
    ]);
  });
}
// Authored by: Moazzam Samoo
