import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/theme/sp_colors.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_pin_keypad.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

Future<void> _tapDigit(WidgetTester tester, String digit) async {
  final finder = find.descendant(
    of: find.byType(SpPinKeypad),
    matching: find.text(digit),
  );
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Future<void> _tapBackspace(WidgetTester tester) async {
  final finder = find.descendant(
    of: find.byType(SpPinKeypad),
    matching: find.byIcon(Icons.backspace_outlined),
  );
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pump();
}

Finder _keypadBiometricFinder() => find.descendant(
      of: find.byType(SpPinKeypad),
      matching: find.byIcon(Icons.fingerprint_rounded),
    );

Future<void> _tapPin(WidgetTester tester, String pin) async {
  for (var i = 0; i < pin.length; i++) {
    await _tapDigit(tester, pin[i]);
  }
}

void main() {
  testWidgets(
      '10 App Lock Setup fits without scrolling, highlights confirm & confirmed borders, and unlocks to Home',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final controller = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.appLockSetup,
      ),
    );
    await tester.pump();

    expect(find.text('App Lock'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget, reason: 'the PIN is optional (owner, 2026-12-08)');
    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
    expect(find.text('Protect showroom cash'), findsNothing);
    expect(find.text('Fingerprint unlock'), findsNothing);
    expect(find.text('Auto-lock after 1 minute'), findsNothing);
    expect(_keypadBiometricFinder(), findsNothing);

    // Keypad fits completely above Continue button without scrolling
    final continueBtn = find.widgetWithText(ElevatedButton, 'Continue');
    final digit0 = find.descendant(
      of: find.byType(SpPinKeypad),
      matching: find.text('0'),
    );
    final backspaceIcon = find.descendant(
      of: find.byType(SpPinKeypad),
      matching: find.byIcon(Icons.backspace_outlined),
    );
    expect(
      tester.getBottomLeft(digit0).dy,
      lessThanOrEqualTo(tester.getTopLeft(continueBtn).dy),
    );
    expect(
      tester.getBottomLeft(backspaceIcon).dy,
      lessThanOrEqualTo(tester.getTopLeft(continueBtn).dy),
    );

    // Incomplete validation
    await tester.tap(continueBtn);
    await tester.pump();
    expect(find.text('Enter all 4 digits to continue.'), findsOneWidget);

    // Enter 2589 -> backspace -> 0 => 2580
    await _tapPin(tester, '2589');
    await _tapBackspace(tester);
    await _tapDigit(tester, '0');

    await tester.tap(continueBtn);
    await tester.pump();

    expect(find.text('Confirm 4-digit App PIN'), findsOneWidget);

    // Confirm step highlights PIN box borders in cyan
    final slot0 = tester.widget<Container>(find.byKey(const Key('pin_slot_0')));
    final confirmDec = slot0.decoration! as BoxDecoration;
    expect((confirmDec.border! as Border).top.color, SpColors.cyan);

    // Mismatch immediately highlights error border & message
    await _tapPin(tester, '2581');
    expect(
      find.text('PINs do not match. Re-enter your 4-digit PIN.'),
      findsOneWidget,
    );
    expect(find.text('PIN confirmed'), findsNothing);
    final mismatchDec = tester
        .widget<Container>(find.byKey(const Key('pin_slot_0')))
        .decoration! as BoxDecoration;
    expect((mismatchDec.border! as Border).top.color, SpColors.errorText);

    // Entering matching 2580 clears mismatch and shows confirmed state
    await _tapPin(tester, '2580');
    expect(find.text('PIN confirmed'), findsOneWidget);
    final matchedDec = tester
        .widget<Container>(find.byKey(const Key('pin_slot_0')))
        .decoration! as BoxDecoration;
    expect((matchedDec.border! as Border).top.color, SpColors.cyan);
    expect(matchedDec.color, SpColors.surfaceKpiCyan);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Enable App Lock'));
    await tester.pumpAndSettle();

    expect(controller.isPinConfigured, isTrue);
    expect(controller.isOwner, isTrue);
    expect(controller.isLocked, isFalse);
    expect(find.text("Today's Sales"), findsOneWidget);
  });

  testWidgets('10 App Lock Setup offers Skip first time, none in Settings edit mode',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    // Skip on the first setup
    final skipCtrl = MockAppController();
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: skipCtrl,
        initialRoute: SpRoutes.appLockSetup,
      ),
    );
    await tester.pump();
    expect(find.text('Skip'), findsOneWidget);

    // Settings mode from another route (args = true)
    final settingsCtrl = MockAppController()..configurePin('1234');
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: settingsCtrl,
        initialRoute: SpRoutes.welcome,
      ),
    );
    await tester.pump();

    final BuildContext navCtx = tester.element(find.text('Showroom Pulse'));
    Navigator.of(navCtx).pushNamed(SpRoutes.appLockSetup, arguments: true);
    await tester.pumpAndSettle();

    expect(find.text('App Lock'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    expect(find.text('Fingerprint unlock'), findsNothing, reason: 'M5: PIN only');
    expect(find.text('Auto-lock after 1 minute'), findsOneWidget);

    await tester.tap(find.text('Auto-lock after 1 minute'));
    await tester.pump();
    expect(settingsCtrl.autoLockEnabled, isFalse);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Change 4-digit PIN'));
    await tester.pump();

    expect(find.text('Set 4-digit App PIN'), findsOneWidget);
    await _tapPin(tester, '4321');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Continue'));
    await tester.pump();
    await _tapPin(tester, '4321');
    expect(find.text('PIN confirmed'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save App Lock'));
    await tester.pumpAndSettle();

    expect(await settingsCtrl.unlockWithPin('4321'), isTrue);
    expect(find.text('Showroom Pulse'), findsOneWidget);
  });

  testWidgets('10 App Lock Unlock rejects wrong PIN, hides business data, supports biometric & Forgot PIN',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..configurePin('1234', biometrics: true)
      ..startOwnerSession(requireLock: true);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.appLock,
      ),
    );
    await tester.pump();

    expect(find.text('Sample Motors · Saddar'), findsOneWidget);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);
    expect(_keypadBiometricFinder(), findsOneWidget);

    // Wrong PIN shows error and clears dots
    await _tapPin(tester, '9999');
    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);
    expect(find.bySemanticsLabel('0 of 4 digits entered'), findsOneWidget);
    expect(controller.isLocked, isTrue);

    // Backspace removes digit
    await _tapDigit(tester, '1');
    expect(find.bySemanticsLabel('1 of 4 digits entered'), findsOneWidget);
    await _tapBackspace(tester);
    expect(find.bySemanticsLabel('0 of 4 digits entered'), findsOneWidget);

    // Correct PIN unlocks to Home
    await _tapPin(tester, '1234');
    await tester.pumpAndSettle();
    expect(controller.isLocked, isFalse);
    expect(find.text("Today's Sales"), findsOneWidget);

    // Biometrics disabled hides fingerprint key; enabled unlocks directly
    controller.updateLockPreferences(biometrics: false);
    controller.lockNow();
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: controller,
        initialRoute: SpRoutes.appLock,
      ),
    );
    await tester.pump();
    expect(_keypadBiometricFinder(), findsNothing);

    controller.updateLockPreferences(biometrics: true);
    await tester.pump();
    await tester.tap(_keypadBiometricFinder());
    await tester.pumpAndSettle();
    expect(controller.isLocked, isFalse);

    // Forgot PIN resets PIN & returns to Welcome (pairing only, M1)
    controller.lockNow();
    await tester.pumpWidget(
      ShowroomPulseApp(
        key: UniqueKey(),
        controller: controller,
        initialRoute: SpRoutes.appLock,
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Forgot PIN? Pair this phone again'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Remove and pair again'));
    await tester.pumpAndSettle();
    expect(controller.isPinConfigured, isFalse);
    expect(controller.isOwner, isFalse);
    expect(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'), findsOneWidget);
  });

  testWidgets('10 App Lock auto-locks owner session on resume, keeps Demo unlocked',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);

    var away = Duration.zero;
    final controller = MockAppController(uptime: () => away)
      ..configurePin('2580', autoLock: true)
      ..startOwnerSession(requireLock: false);

    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: controller,
        initialRoute: SpRoutes.shell,
      ),
    );
    await tester.pump();

    await tester.tap(find.text('Reports'));
    await tester.pump();
    expect(controller.currentWorkspace.activeTabIndex, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    away += const Duration(minutes: 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(controller.isLocked, isTrue);
    expect(find.text('Unlock Showroom Pulse'), findsOneWidget);
    expect(find.textContaining('Rs '), findsNothing);

    await _tapPin(tester, '2580');
    await tester.pump();

    expect(controller.isLocked, isFalse);
    expect(controller.currentWorkspace.activeTabIndex, 1);

    // Demo session does not lock on resume
    controller.startDemo();
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(controller.isLocked, isFalse);
    expect(find.text('Unlock Showroom Pulse'), findsNothing);
  });

  testWidgets('10 App Lock & Setup handle 360dp width, large text, and reduced motion',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.reset);

    final controller = MockAppController()
      ..configurePin('1234')
      ..startOwnerSession(requireLock: true);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          controller: controller,
          initialRoute: SpRoutes.appLock,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 800),
          textScaler: TextScaler.linear(1.4),
          disableAnimations: true,
        ),
        child: ShowroomPulseApp(
          key: UniqueKey(),
          controller: MockAppController(),
          initialRoute: SpRoutes.appLockSetup,
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
// Authored by: Moazzam Samoo
