import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/widgets/app_button.dart';
import 'package:tahir_showroom/app/core/widgets/app_card.dart';
import 'package:tahir_showroom/app/core/widgets/app_progress_bar.dart';
import 'package:tahir_showroom/app/core/widgets/app_text_field.dart';
import 'package:tahir_showroom/app/core/widgets/status_badge.dart';

import '../helpers/pump.dart';

void main() {
  group('AppButton', () {
    testWidgets('shows its text and reacts to taps', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(tester, AppButton(text: 'Save', onPressed: () => taps++));
      expect(find.text('Save'), findsOneWidget);
      await tester.tap(find.text('Save'));
      expect(taps, 1);
    });

    testWidgets('does not react while loading', (tester) async {
      var taps = 0;
      await pumpWidgetInApp(
          tester, AppButton(text: 'Save', isLoading: true, onPressed: () => taps++));
      await tester.tap(find.byType(AppButton), warnIfMissed: false);
      expect(taps, 0);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('renders every variant in light and dark', (tester) async {
      for (final dark in [false, true]) {
        await pumpWidgetInApp(
          tester,
          Column(children: [
            for (final v in AppButtonVariant.values)
              AppButton(text: v.name, variant: v, onPressed: () {}, icon: Icons.add),
          ]),
          dark: dark,
        );
        for (final v in AppButtonVariant.values) {
          expect(find.text(v.name), findsOneWidget);
        }
      }
    });
  });

  group('AppCard', () {
    testWidgets('shows its child and handles taps', (tester) async {
      var tapped = false;
      await pumpWidgetInApp(tester, AppCard(onTap: () => tapped = true, child: const Text('Inside')));
      await tester.tap(find.text('Inside'));
      expect(tapped, isTrue);
    });
  });

  group('AppTextField', () {
    testWidgets('shows label and accepts text', (tester) async {
      final c = TextEditingController();
      await pumpWidgetInApp(tester, AppTextField(label: 'Customer Name', controller: c));
      expect(find.text('Customer Name'), findsWidgets);
      await tester.enterText(find.byType(TextField), 'Ali');
      expect(c.text, 'Ali');
    });
  });

  group('AppProgressBar', () {
    testWidgets('shows the percentage when asked', (tester) async {
      await pumpWidgetInApp(tester, const AppProgressBar(progress: 0.42, showPercentage: true));
      expect(find.textContaining('42'), findsOneWidget);
    });

    testWidgets('accepts values outside 0..1 without errors', (tester) async {
      await pumpWidgetInApp(tester, const Column(children: [
        AppProgressBar(progress: -0.5),
        AppProgressBar(progress: 1.7),
      ]));
      expect(tester.takeException(), isNull);
    });
  });

  group('StatusBadge', () {
    testWidgets('labels each bike status', (tester) async {
      await pumpWidgetInApp(tester, const Column(children: [
        StatusBadge(status: BikeStatus.available),
        StatusBadge(status: BikeStatus.sold),
        StatusBadge(status: BikeStatus.pending, isCompact: true),
      ]));
      expect(find.textContaining('Available'), findsOneWidget);
      expect(find.textContaining('Sold'), findsOneWidget);
      expect(find.textContaining('Pending'), findsOneWidget);
    });
  });
}
