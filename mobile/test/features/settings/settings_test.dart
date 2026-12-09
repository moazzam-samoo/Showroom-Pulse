import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/data/models/subscription_info.dart';
import 'package:showroom_pulse_mobile/features/about/about_us_screen.dart';
import 'package:showroom_pulse_mobile/features/more/more_screen.dart';
import 'package:showroom_pulse_mobile/features/settings/settings_screen.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      'About Us opens from More and Settings and Back returns to its tab',
      (tester) async {
    final controller = MockAppController()..startOwnerSession();
    addTearDown(controller.dispose);
    await tester.pumpWidget(ShowroomPulseApp(
      controller: controller,
      initialRoute: SpRoutes.shell,
    ));

    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();

    Future<void> tapRow(Type screen, String title) async {
      final row = find.text(title);
      await tester.scrollUntilVisible(row, 120,
          scrollable: find.descendant(
              of: find.byType(screen), matching: find.byType(Scrollable)));
      await tester.tap(row);
      await tester.pumpAndSettle();
    }

    await tapRow(MoreScreen, 'About Us');
    expect(find.byType(AboutUsScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(MoreScreen), findsOneWidget);

    await tapRow(MoreScreen, 'Settings');
    await tapRow(SettingsScreen, 'About Us');
    expect(find.byType(AboutUsScreen), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(controller.isOwner, isTrue);
  });

  testWidgets(
      '15 Settings shows workspace, 8 Cloud states with zero prices, toggles, and confirmed Sign Out',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 884);
    addTearDown(tester.view.reset);

    final controller = MockAppController()..startOwnerSession();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('More'));
    await tester.pump();
    final settingsRow = find.text('Settings');
    await tester.scrollUntilVisible(
      settingsRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(settingsRow);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Sample Motors'), findsOneWidget);
    expect(find.text('Owner · Saddar'), findsOneWidget);

    final planHighlight = find.byKey(const Key('settings_plan_highlight_card'));
    expect(planHighlight, findsOneWidget);
    expect(
      find.descendant(of: planHighlight, matching: find.text('CLOUD PLAN')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: planHighlight, matching: find.text('Max · 6 Months')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: planHighlight, matching: find.text('182 days left')),
      findsOneWidget,
    );

    expect(find.text('Cloud Active'), findsOneWidget);
    expect(find.text('Paid until 10 Jun 2027'), findsOneWidget);
    expect(find.text('1 / 5'), findsOneWidget);

    final validUntilFinder =
        find.byKey(const Key('settings_valid_until_value'));
    final phonesUsedFinder =
        find.byKey(const Key('settings_phones_used_value'));
    expect(validUntilFinder, findsOneWidget);
    expect(phonesUsedFinder, findsOneWidget);
    expect(
      (tester.getTopRight(validUntilFinder).dx -
              tester.getTopRight(phonesUsedFinder).dx)
          .abs(),
      lessThanOrEqualTo(1.0),
    );
    expect(find.text('Cloud plan is managed on your Windows PC: Settings → Cloud'),
        findsOneWidget);

    // Store-safe: zero prices or Pay links
    expect(find.textContaining('Rs '), findsNothing);
    expect(find.textContaining('\$'), findsNothing);
    expect(find.textContaining('Pay now'), findsNothing);

    // Cycle through all 8 CloudPlanKind states
    for (final kind in CloudPlanKind.values) {
      controller.setCloudPlanKind(kind);
      await tester.pump();
      expect(find.text(controller.subscription.statusBadge), findsOneWidget);
      expect(
          find.text(controller.subscription.phonesUsageLabel), findsOneWidget);
      expect(find.textContaining('Rs '), findsNothing);
      expect(find.textContaining('\$'), findsNothing);
    }
    controller.setCloudPlanKind(CloudPlanKind.active);
    await tester.pump();

    // Payment reminder toggle
    expect(controller.currentWorkspace.dueEmiAlertsEnabled, isTrue);
    await tester.tap(find.text('Payment Reminders'));
    await tester.pump();
    expect(controller.currentWorkspace.dueEmiAlertsEnabled, isFalse);

    // App Lock link
    await tester.tap(find.text('App Lock'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-lock after 1 minute'), findsOneWidget);
    expect(find.text('Fingerprint unlock'), findsNothing);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Account & Privacy link
    await tester.tap(find.text('Account & Privacy'));
    await tester.pumpAndSettle();
    expect(find.text('Saved documents'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    // Sign Out dialog: cancel keeps session, confirm returns to Welcome
    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(controller.isOwner, isTrue);

    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign Out'));
    await tester.pumpAndSettle();
    expect(controller.isOwner, isFalse);
    expect(find.text('Enter Pairing Code'), findsOneWidget);
  });

  testWidgets(
      '15 Settings handles 360dp width and 1.4x text scale without overflow',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..startOwnerSession()
      ..setCloudPlanKind(CloudPlanKind.paymentPending);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.shell,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('More'));
    await tester.pump();
    final settingsRow = find.text('Settings');
    await tester.scrollUntilVisible(
      settingsRow,
      120,
      scrollable: find.descendant(
        of: find.byType(MoreScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.tap(settingsRow);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
