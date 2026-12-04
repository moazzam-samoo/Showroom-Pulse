import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/core/services/backup_service.dart';
import 'package:tahir_showroom/app/core/services/sync_key_repair.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';

import '../helpers/test_env.dart';

/// R0.2: every synced record has a `uid` that is the same on every device
/// and the `branchId` it belongs to. Plan: docs/plans/multi-branch-sync-mobile.md.
void main() {
  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  final uuidV4 = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

  /// One row in each of the 14 synced collections.
  Future<void> addOneOfEach() async {
    final isar = env.isar;
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer); // also adds its Sale
    final sale = (await isar.sales.where().findFirst())!;
    await isar.writeTxn(() async {
      await isar.appSettings.put(AppSettings());
      await isar.payments.put(Payment()
        ..contractId = contract.id
        ..amount = 5000);
      await isar.witness.put(Witness()
        ..fullName = 'W'
        ..cnicNumber = '42101-1111111-1'
        ..phoneNumber = '0300'
        ..contractId = contract.id);
      await isar.suppliers.put(Supplier()
        ..name = 'S'
        ..cnic = ''
        ..phone = '');
      await isar.purchaseBatchs.put(PurchaseBatch()
        ..purchaseDate = DateTime(2026, 12, 1)
        ..totalAmount = 1
        ..totalUnits = 1);
      await isar.expenses.put(Expense()
        ..category = 'Rent'
        ..amount = 1
        ..date = DateTime(2026, 12, 1));
      await isar.investments.put(Investment()
        ..amount = 1
        ..date = DateTime(2026, 12, 1)
        ..type = InvestmentTypeEnum.capitalInjection);
      await isar.taxConfigs.put(TaxConfig());
      await isar.saleTaxRecords.put(SaleTaxRecord()
        ..saleId = sale.id
        ..receiptNumber = 'R-1'
        ..netPaisa = 10000000
        ..taxPaisa = 100000
        ..grossPaisa = 10100000
        ..upfrontPaisa = 100000
        ..lines = [
          SaleTaxLine()
            ..name = 'Sales tax'
            ..amountPaisa = 100000,
        ]);
      await isar.taxRemittances.put(TaxRemittance()
        ..amountPaisa = 100000
        ..reference = 'CPR-1');
    });
  }

  Future<Map<String, List<SyncKeyed>>> synced() async {
    final isar = env.isar;
    return {
      'bikes': await isar.bikes.where().findAll(),
      'customers': await isar.customers.where().findAll(),
      'contracts': await isar.installmentContracts.where().findAll(),
      'payments': await isar.payments.where().findAll(),
      'witnesses': await isar.witness.where().findAll(),
      'suppliers': await isar.suppliers.where().findAll(),
      'batches': await isar.purchaseBatchs.where().findAll(),
      'sales': await isar.sales.where().findAll(),
      'expenses': await isar.expenses.where().findAll(),
      'investments': await isar.investments.where().findAll(),
      'settings': await isar.appSettings.where().findAll(),
      'taxConfig': await isar.taxConfigs.where().findAll(),
      'taxRecords': await isar.saleTaxRecords.where().findAll(),
      'remittances': await isar.taxRemittances.where().findAll(),
    };
  }

  Map<String, List<(String, String)>> keysOf(Map<String, List<SyncKeyed>> rows) =>
      {for (final e in rows.entries) e.key: [for (final r in e.value) (r.uid, r.branchId)]};

  /// Makes rows look like data saved before R0.2: the fields are not in the
  /// stored object at all (null in the file), exactly like a real old database.
  Future<void> makeLegacy() async {
    final isar = env.isar;
    Future<void> strip(Future<List<Map<String, dynamic>>> Function() export, IsarCollection<dynamic> col) async {
      final rows = await export();
      for (final r in rows) {
        r
          ..remove('uid')
          ..remove('branchId');
      }
      await isar.writeTxn(() async {
        await col.clear();
        await col.importJson(rows);
      });
    }

    await strip(() => isar.bikes.where().exportJson(), isar.bikes);
    await strip(() => isar.customers.where().exportJson(), isar.customers);
    await strip(() => isar.installmentContracts.where().exportJson(), isar.installmentContracts);
    await strip(() => isar.payments.where().exportJson(), isar.payments);
    await strip(() => isar.witness.where().exportJson(), isar.witness);
    await strip(() => isar.suppliers.where().exportJson(), isar.suppliers);
    await strip(() => isar.purchaseBatchs.where().exportJson(), isar.purchaseBatchs);
    await strip(() => isar.sales.where().exportJson(), isar.sales);
    await strip(() => isar.expenses.where().exportJson(), isar.expenses);
    await strip(() => isar.investments.where().exportJson(), isar.investments);
    await strip(() => isar.appSettings.where().exportJson(), isar.appSettings);
    await strip(() => isar.taxConfigs.where().exportJson(), isar.taxConfigs);
    await strip(() => isar.saleTaxRecords.where().exportJson(), isar.saleTaxRecords);
    await strip(() => isar.taxRemittances.where().exportJson(), isar.taxRemittances);
    final rows = (await synced()).values.expand((l) => l);
    expect(rows.every((r) => r.uid.isEmpty && r.branchId.isEmpty), isTrue, reason: 'fixture');
  }

  test('every synced record gets its own uid when it is created', () async {
    await addOneOfEach();
    final rows = (await synced()).values.expand((l) => l).toList();
    expect(rows, hasLength(14));
    for (final r in rows) {
      expect(r.uid, matches(uuidV4), reason: '${r.runtimeType}');
    }
    expect(rows.map((r) => r.uid).toSet(), hasLength(14));
  });

  test('reading a record again gives the same uid', () async {
    final bike = await env.addBike();
    final a = (await env.isar.bikes.get(bike.id))!.uid;
    final b = (await env.isar.bikes.get(bike.id))!.uid;
    expect(a, bike.uid);
    expect(b, bike.uid);
  });

  test('an edit keeps the uid', () async {
    final bike = await env.addBike();
    final loaded = (await env.isar.bikes.get(bike.id))!..color = 'Blue';
    await env.isar.writeTxn(() => env.isar.bikes.put(loaded));
    expect((await env.isar.bikes.get(bike.id))!.uid, bike.uid);
  });

  test('a new record belongs to the main branch', () async {
    SyncKeys.branchId = 'branch-main';
    final bike = await env.addBike();
    expect((await env.isar.bikes.get(bike.id))!.branchId, 'branch-main');
  });

  test('the user table is local and not synced', () {
    expect(User(), isNot(isA<SyncKeyed>()));
  });

  group('repair of data saved before R0.2', () {
    test('gives every old row a uid and the main branch', () async {
      await addOneOfEach();
      await makeLegacy();

      final filled = await SyncKeyRepair(env.isar).run();

      expect(filled, 14);
      final main = (await env.isar.appSettings.where().findFirst())!.mainBranchUid;
      expect(main, matches(uuidV4));
      expect(SyncKeys.branchId, main);
      final rows = (await synced()).values.expand((l) => l).toList();
      for (final r in rows) {
        expect(r.uid, matches(uuidV4), reason: '${r.runtimeType}');
        expect(r.branchId, main, reason: '${r.runtimeType}');
      }
      expect(rows.map((r) => r.uid).toSet(), hasLength(14));
    });

    test('running it again changes nothing', () async {
      await addOneOfEach();
      await makeLegacy();
      await SyncKeyRepair(env.isar).run();
      final before = keysOf(await synced());

      expect(await SyncKeyRepair(env.isar).run(), 0);
      expect(keysOf(await synced()), before);
    });

    test('keeps a uid that is already there', () async {
      final bike = await env.addBike();
      await SyncKeyRepair(env.isar).run();
      expect((await env.isar.bikes.get(bike.id))!.uid, bike.uid);
    });

    test('two rows with the same uid: the older keeps it, the newer gets its own (once)', () async {
      final a = await env.addBike(engine: 'E1', chassis: 'C1');
      final b = await env.addBike(engine: 'E2', chassis: 'C2');
      final c = await env.addCustomer();
      await SyncKeyRepair(env.isar).run();
      await env.isar.writeTxn(() async {
        await env.isar.bikes.put((await env.isar.bikes.get(b.id))!..uid = a.uid);
        await env.isar.customers.put((await env.isar.customers.get(c.id))!..uid = a.uid); // other table: fine
        // A database from before this check (version 1).
        await env.isar.appSettings.put((await env.isar.appSettings.where().findFirst())!..syncKeysVersion = 1);
      });

      expect(await SyncKeyRepair(env.isar).run(), 1);
      expect((await env.isar.bikes.get(a.id))!.uid, a.uid);
      final newUid = (await env.isar.bikes.get(b.id))!.uid;
      expect(newUid, allOf(matches(uuidV4), isNot(a.uid)));
      expect((await env.isar.customers.get(c.id))!.uid, a.uid);
      expect(await SyncKeyRepair(env.isar).run(), 0);
    });

    test('a tax receipt saved before saleUid gets its sale uid, unless it was cancelled', () async {
      final bike = await env.addBike();
      final contract = await env.addContract(bike: bike, customer: await env.addCustomer());
      final sale = (await env.isar.sales.where().findFirst())!;
      await env.isar.writeTxn(() => env.isar.saleTaxRecords.putAll([
            SaleTaxRecord()
              ..saleId = sale.id
              ..receiptNumber = 'R-1',
            SaleTaxRecord()
              ..saleId = sale.id
              ..receiptNumber = 'R-2'
              ..cancelledAt = DateTime(2026, 12, 1),
          ]));
      expect(contract.id, isPositive);

      await SyncKeyRepair(env.isar).run();
      final byNumber = {for (final t in await env.isar.saleTaxRecords.where().findAll()) t.receiptNumber: t};
      expect(byNumber['R-1']!.saleUid, sale.uid);
      expect(byNumber['R-2']!.saleUid, '');
    });

    test('on an empty database it makes the settings row with a main branch', () async {
      await SyncKeyRepair(env.isar).run();
      final settings = await env.isar.appSettings.where().findAll();
      expect(settings, hasLength(1));
      expect(settings.single.mainBranchUid, matches(uuidV4));
      expect(settings.single.branchId, settings.single.mainBranchUid);
    });
  });

  group('backup', () {
    late BackupService backup;
    setUp(() => backup = BackupService(env.isarService, env.fileService));

    Future<void> restore(Map<String, dynamic> data) async {
      final json = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;
      await env.isar.writeTxn(() => env.isar.clear());
      await backup.deserializeAllData(json);
    }

    test('a round-trip keeps uid and branchId of every collection', () async {
      await addOneOfEach();
      await SyncKeyRepair(env.isar).run();
      final before = keysOf(await synced());

      await restore(await backup.exportDataAsJson());

      expect(keysOf(await synced()), before);
    });

    test('a backup with two records of the same uid is refused before anything is written', () async {
      await env.addBike(engine: 'E1', chassis: 'C1');
      await env.addBike(engine: 'E2', chassis: 'C2');
      final data = await backup.exportDataAsJson();
      final bikes = (data['bikes'] as List).cast<Map<String, dynamic>>();
      bikes[1]['uid'] = bikes[0]['uid'];

      await env.isar.writeTxn(() => env.isar.clear());
      await expectLater(backup.deserializeAllData(jsonDecode(jsonEncode(data)) as Map<String, dynamic>),
          throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('same id'))));
      expect(await env.isar.bikes.count(), 0);
      expect(await env.isar.suppliers.count(), 0);
    });

    test('a backup made before uids existed gets them from the repair', () async {
      await addOneOfEach();
      final data = await backup.exportDataAsJson();
      void strip(Object? v) {
        if (v is Map) {
          v
            ..remove('uid')
            ..remove('branchId')
            ..remove('mainBranchUid');
        }
        if (v is List) v.forEach(strip);
      }

      data.values.forEach(strip);

      await restore(data);
      final restored = (await synced()).values.expand((l) => l).toList();
      expect(restored.every((r) => r.uid.isEmpty && r.branchId.isEmpty), isTrue);

      expect(await SyncKeyRepair(env.isar).run(), 14);
      final rows = (await synced()).values.expand((l) => l).toList();
      expect(rows.every((r) => uuidV4.hasMatch(r.uid)), isTrue);
      expect(rows.map((r) => r.uid).toSet(), hasLength(14));
    });
  });
}
// Authored by: Moazzam Samoo
