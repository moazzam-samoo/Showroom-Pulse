import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/app.dart';
import 'package:showroom_pulse_mobile/core/navigation/sp_routes.dart';
import 'package:showroom_pulse_mobile/core/widgets/sp_logo.dart';
import 'package:showroom_pulse_mobile/state/mock_app_controller.dart';

void main() {
  testWidgets(
      '02 Welcome renders brand, actions, and navigates to entry routes',
      (tester) async {
    await tester.pumpWidget(
      ShowroomPulseApp(
        controller: MockAppController(),
        initialRoute: SpRoutes.welcome,
      ),
    );
    await tester.pump();

    expect(find.byType(SpLogo), findsOneWidget);
    expect(find.text('Showroom Pulse'), findsOneWidget);
    expect(
      find.text(
        'See your showroom sales, stock, and installments on your phone.',
      ),
      findsOneWidget,
    );
    expect(find.text('Privacy'), findsOneWidget);
    expect(find.text('About Us'), findsOneWidget);
    final aboutButton = find.widgetWithText(TextButton, 'About Us');
    final privacyButton = find.widgetWithText(TextButton, 'Privacy');
    final welcome = tester.getRect(find.byType(Scaffold));
    expect(
        tester.getRect(aboutButton).left - welcome.left, lessThanOrEqualTo(16));
    expect(welcome.right - tester.getRect(privacyButton).right,
        lessThanOrEqualTo(16));
    expect(find.text('Sign In'), findsNothing);
    expect(find.text('Enter Pairing Code'), findsOneWidget);
    expect(find.text('View Demo'), findsOneWidget);

    expect(
      tester
          .getSize(find.widgetWithText(ElevatedButton, 'Enter Pairing Code'))
          .height,
      greaterThanOrEqualTo(48),
    );

    await tester.tap(find.text('Enter Pairing Code'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter Pairing Code'), findsWidgets);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Account & Privacy'), findsWidgets);
  });

  testWidgets(
      'About Us opens offline with both logos, team credits and app details',
      (tester) async {
    final controller = MockAppController(firebaseReady: false);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ShowroomPulseApp(
      controller: controller,
      initialRoute: SpRoutes.welcome,
    ));
    expect(tester.getCenter(find.text('About Us')).dx,
        lessThan(tester.getCenter(find.text('Privacy')).dx));
    await tester.tap(find.text('About Us'));
    await tester.pumpAndSettle();

    expect(find.text('About Us'), findsOneWidget);
    expect(find.bySemanticsLabel('University of Sindh logo'), findsOneWidget);
    final uos = find.byWidgetPredicate((widget) =>
        widget is Image && widget.semanticLabel == 'University of Sindh logo');
    final imcs = find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'IMCS logo');
    expect(imcs, findsOneWidget);
    expect(tester.widget<Image>(uos).image,
        const AssetImage('assets/uos-logo.png'));
    expect(tester.widget<Image>(imcs).image,
        const AssetImage('assets/imcs_logo.png'));
    expect(tester.getSize(uos), const Size(84, 106));
    expect(tester.getSize(imcs), const Size.square(84));
    expect(tester.getSize(uos).width, tester.getSize(imcs).width);
    expect(find.text('Developed by Students of IMCS'), findsOneWidget);
    expect(find.text('Moazam Samoo'), findsOneWidget);
    expect(find.text('2K23/CSM/76'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Shumaila Mallah'), 150);
    expect(tester.getTopLeft(find.text('Moazam Samoo')).dy,
        lessThan(tester.getTopLeft(find.text('Tameer Khyber')).dy));
    expect(tester.getTopLeft(find.text('Tameer Khyber')).dy,
        lessThan(tester.getTopLeft(find.text('Shumaila Mallah')).dy));
    expect(find.text('2K23/CSM/138'), findsOneWidget);
    expect(find.text('Shumaila Mallah'), findsOneWidget);
    expect(find.text('2K23/CSM/130'), findsOneWidget);
    expect(find.text('Graphic & UI UX Designer & Front-end Developer'),
        findsOneWidget);
    await tester.scrollUntilVisible(find.text('About the App'), 150);
    expect(find.text('About the App'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Enter Pairing Code'), findsOneWidget);
  });

  testWidgets(
      '02 Welcome adapts across 360/390/430 widths and 1.5x text without overflow',
      (tester) async {
    for (final width in [360.0, 390.0, 430.0]) {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = Size(width, 844);

      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(
            size: Size(width, 844),
            textScaler: const TextScaler.linear(1.5),
          ),
          child: ShowroomPulseApp(
            controller: MockAppController(),
            initialRoute: SpRoutes.welcome,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.reset);
  });
}
// Authored by: Moazzam Samoo
