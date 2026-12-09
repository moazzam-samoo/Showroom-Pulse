import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/settings/presentation/widgets/developer_credits.dart';

/// Settings sidebar footer: both logos, the team, no overflow at the
/// sidebar's width in light and dark.
void main() {
  for (final dark in [false, true]) {
    testWidgets('credits fit the sidebar (${dark ? 'dark' : 'light'})', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: dark ? ThemeData.dark() : ThemeData.light(),
        home: const Scaffold(body: Align(alignment: Alignment.bottomLeft, child: SizedBox(width: 188, child: DeveloperCredits()))),
      ));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Built by IMCS\nFinal Year Students'), findsOneWidget);
      expect(find.text('University of Sindh, Jamshoro'), findsOneWidget);
      for (final n in ['Moazam Samoo', 'Shumaila Mustafa', 'Tameer Khyber']) {
        expect(find.text(n), findsOneWidget);
      }
      final assets = tester.widgetList<Image>(find.byType(Image)).map((i) => (i.image as AssetImage).assetName);
      expect(assets, containsAll(['assets/about/uos_logo.png', 'assets/about/imcs_logo.png']));
    });
  }
}
// Authored by: Moazzam Samoo
