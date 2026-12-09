import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/core/theme/sp_colors.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_bottom_nav_shell.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_buttons.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_demo_banner.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_filter_pills.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_labeled_field.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_pin_keypad.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_state_view.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_status_badge.dart';
import 'package:showroom_pulse_mobile/state/app_scenarios.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

import '../helpers/pump_app.dart';

void main() {
  test('MockAppController isolates owner and demo sessions cleanly', () {
    final controller = MockAppController()..startOwnerSession();
    final firstAlertId = controller.currentWorkspace.alerts.first.id;
    controller.setStockSearchQuery('CG125');

    controller.startDemo();
    expect(controller.sessionMode, SessionMode.demo);
    expect(controller.currentWorkspace.stockQuery, isEmpty);
    controller.markAlertRead(firstAlertId);
    controller.setStockSearchQuery('CD70');

    controller.exitDemo();
    expect(controller.sessionMode, SessionMode.signedOut);

    controller.startOwnerSession();
    expect(controller.currentWorkspace.stockQuery, 'CG125');
    expect(controller.currentWorkspace.isAlertRead(firstAlertId), isFalse);
  });

  testWidgets('shared controls enforce colors, touch targets, validation, and states',
      (tester) async {
    var tapped = false;
    var retried = false;
    var exitedDemo = false;
    final textController = TextEditingController();
    addTearDown(textController.dispose);

    await pumpMobileWidget(
      tester,
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SpDemoBanner(onExitDemo: () => exitedDemo = true),
              const SizedBox(height: 12),
              SpPrimaryButton(
                label: 'Sign In',
                onPressed: () => tapped = true,
              ),
              const SizedBox(height: 8),
              SpSecondaryButton(
                label: 'Enter Pairing Code',
                onPressed: () {},
              ),
              const SizedBox(height: 8),
              SpLabeledField(
                label: 'Password',
                controller: textController,
                obscureText: true,
                errorText: 'Enter at least 8 characters',
              ),
              const SizedBox(height: 8),
              SpFilterPills<String>(
                options: const ['Available', 'Sold'],
                selected: 'Available',
                labelBuilder: (v) => v,
                onSelected: (_) {},
              ),
              const SizedBox(height: 8),
              const SpStatusBadge(
                label: 'Updated',
                icon: Icons.cloud_done_outlined,
              ),
              const SizedBox(height: 8),
              SpStateView.error(
                message: 'Connection unavailable',
                onRetry: () => retried = true,
              ),
              const SizedBox(height: 8),
              SpPinKeypad(
                onDigit: (_) {},
                onBackspace: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Demo · Nothing is saved'), findsOneWidget);
    await tester.tap(find.text('Exit Demo'));
    expect(exitedDemo, isTrue);

    final primaryButtonFinder = find.widgetWithText(ElevatedButton, 'Sign In');
    final btnSize = tester.getSize(primaryButtonFinder);
    expect(btnSize.height, greaterThanOrEqualTo(48));
    final elevated = tester.widget<ElevatedButton>(primaryButtonFinder);
    expect(
      elevated.style?.backgroundColor?.resolve(<WidgetState>{}),
      SpColors.navy,
    );

    await tester.tap(primaryButtonFinder);
    expect(tapped, isTrue);

    expect(find.text('Enter at least 8 characters'), findsOneWidget);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(find.byTooltip('Hide password'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  testWidgets(
      'SpBottomNavShell preserves tab scroll and state across widths and large text',
      (tester) async {
    final controller = MockAppController()..startDemo();
    final homeScroll = ScrollController();
    addTearDown(homeScroll.dispose);

    await pumpMobileWidget(
      tester,
      controller: controller,
      size: const Size(360, 844),
      textScale: 1.4,
      disableAnimations: true,
      child: SpBottomNavShell(
        homeBuilder: (_) => ListView.builder(
          controller: homeScroll,
          itemCount: 30,
          itemBuilder: (_, i) => ListTile(title: Text('Home item $i')),
        ),
        reportsBuilder: (_) => const Center(child: Text('Reports root')),
        moreBuilder: (_) => const Center(child: Text('More root')),
      ),
    );

    expect(tester.takeException(), isNull);
    await tester.drag(find.text('Home item 0'), const Offset(0, -300));
    await tester.pump();
    final savedOffset = homeScroll.offset;
    expect(savedOffset, greaterThan(0));

    await tester.tap(find.text('Reports'));
    await tester.pump();
    expect(find.text('Reports root'), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(homeScroll.offset, savedOffset);
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
