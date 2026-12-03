import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/features/procurement/domain/supplier_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late SupplierService service;

  setUp(() async {
    env = await TestEnv.create();
    service = SupplierService();
  });
  tearDown(() => env.dispose());

  group('createSupplier', () {
    test('two suppliers without a CNIC both survive', () async {
      await service.createSupplier('Dealer A', '', '0300');
      await service.createSupplier('Dealer B', '', '0301');

      final names = (await env.isar.suppliers.where().findAll()).map((s) => s.name);
      expect(names, containsAll(['Dealer A', 'Dealer B']));
    });

    test('a duplicate CNIC is rejected and the existing supplier is kept', () async {
      final a = await service.createSupplier('Dealer A', '35201-1', '0300');

      await expectLater(
        service.createSupplier('Dealer B', '35201-1', '0301'),
        throwsArgumentError,
      );

      final all = await env.isar.suppliers.where().findAll();
      expect(all.single.id, a.id);
      expect(all.single.name, 'Dealer A');
    });
  });

  group('updateSupplier', () {
    test('cannot take another supplier\'s CNIC', () async {
      await service.createSupplier('Dealer A', '111', '0300');
      final b = await service.createSupplier('Dealer B', '222', '0301');

      await expectLater(
        service.updateSupplier(b, 'Dealer B', '111', '0301'),
        throwsArgumentError,
      );
      expect((await env.isar.suppliers.get(b.id))!.cnic, '222');
    });

    test('keeping its own CNIC is fine', () async {
      final a = await service.createSupplier('Dealer A', '111', '0300');
      await service.updateSupplier(a, 'Dealer A2', '111', '0399');
      expect((await env.isar.suppliers.get(a.id))!.name, 'Dealer A2');
    });
  });
}
