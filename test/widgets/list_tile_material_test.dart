import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/widgets/tile_list_surface.dart';

import '../helpers/pump.dart';

void main() {
  testWidgets('selectable tiles inside a coloured panel do not trigger the ink warning',
      (tester) async {
    await pumpWidgetInApp(
      tester,
      Container(
        height: 200,
        decoration: BoxDecoration(
          color: Colors.blueGrey,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TileListSurface(
          child: ListView(children: [
            ListTile(
              selected: true,
              selectedTileColor: Colors.cyan.withValues(alpha: 0.1),
              title: const Text('Dealer'),
              onTap: () {},
            ),
          ]),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Dealer'), findsOneWidget);
  });
}
