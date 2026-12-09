import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/procurement/domain/supplier_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  group('SupplierService.findDuplicateIdentifiers', () {
    test('reports engine/chassis numbers already in the DB', () async {
      await env.addBike(engine: 'E1', chassis: 'C1');

      final dups = await SupplierService().findDuplicateIdentifiers([
        (engine: 'E1', chassis: 'NEW'),
        (engine: 'E2', chassis: 'C2'),
      ]);

      expect(dups, ['Engine No. E1']);
    });

    test('reports repeats inside the same batch', () async {
      final dups = await SupplierService().findDuplicateIdentifiers([
        (engine: 'E5', chassis: 'C5'),
        (engine: 'E6', chassis: 'C5'),
      ]);
      expect(dups, ['Chassis No. C5']);
    });

    test('ignores the bikes being edited', () async {
      final bike = await env.addBike(engine: 'E1', chassis: 'C1');
      final dups = await SupplierService().findDuplicateIdentifiers(
        [(engine: 'E1', chassis: 'C1')],
        ignoreBikeIds: {bike.id},
      );
      expect(dups, isEmpty);
    });
  });
}
