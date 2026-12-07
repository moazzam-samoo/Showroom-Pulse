import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/app_settings.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/expense.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/publish_state.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/data/models/supplier.dart';
import 'package:tahir_showroom/app/data/models/user.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

import '../../helpers/test_env.dart';

/// What the branch PC publishes for the phone (R1): one record per synced
/// row, money in paisa, references by uid, nothing local to the PC.
void main() {
  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<List<SyncRecord>> snapshot() => CloudRecords.snapshot(env.isar);
  Future<SyncRecord> one(String type) async => (await snapshot()).singleWhere((r) => r.type == type);

  test('a bike: prices in paisa, its batch by uid, no photo file names', () async {
    final batch = PurchaseBatch()
      ..purchaseDate = DateTime(2026, 11, 2)
      ..totalAmount = 150000
      ..totalUnits = 1;
    await env.isar.writeTxn(() => env.isar.purchaseBatchs.put(batch));
    final bike = await env.addBike(engine: 'E1', chassis: 'C1', purchase: 150000.5);
    bike
      ..cashSalePrice = 185000
      ..imageFilename = 'bike_E1.jpg'
      ..purchaserCnicFrontFilename = 'x.jpg'
      ..status = BikeStatusEnum.installment
      ..dateAdded = DateTime(2026, 11, 3, 10, 30)
      ..batch.value = batch;
    await env.isar.writeTxn(() async {
      await env.isar.bikes.put(bike);
      await bike.batch.save();
    });

    final r = await one('bike');
    expect((r.uid, r.branchId, r.deleted), (bike.uid, bike.branchId, false));
    expect(r.data['engineNumber'], 'E1');
    expect(r.data['purchasePricePaisa'], 15000050);
    expect(r.data['cashSalePricePaisa'], 18500000);
    expect(r.data['status'], 'installment');
    expect(r.data['condition'], 'newBike');
    expect(r.data['batchUid'], batch.uid);
    expect(r.data['dateAdded'], '2026-11-03T10:30:00.000');
    expect(r.data.keys.where((k) => k.toLowerCase().contains('filename')), isEmpty);
    expect(r.data.containsKey('purchasePrice'), isFalse);
  });

  test('a contract points to its bike and customer by uid', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer, total: 130000, down: 10000);

    final r = await one('contract');
    expect(r.uid, contract.uid);
    expect(r.data['bikeUid'], bike.uid);
    expect(r.data['customerUid'], customer.uid);
    expect(r.data['totalAmountPaisa'], 13000000);
    expect(r.data['downPaymentPaisa'], 1000000);
    expect(r.data['status'], 'active');
    expect(r.data.containsKey('bikeId'), isFalse);
  });

  test('a payment points to its contract; an old cash payment (contract 0) has none', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer);
    await env.isar.writeTxn(() async {
      await env.isar.payments.put(Payment()
        ..contractId = contract.id
        ..amount = 10000
        ..paymentDate = DateTime(2026, 12, 1));
      await env.isar.payments.put(Payment()
        ..contractId = 0
        ..amount = 5);
    });

    final payments = (await snapshot()).where((r) => r.type == 'payment').toList();
    expect(payments.map((p) => (p.data['contractUid'], p.data['amountPaisa'])),
        unorderedEquals([(contract.uid, 1000000), (null, 500)]));
  });

  test('witnesses: of a contract, or of a cash sale (stored as minus the sale id)', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer);
    final cashSale = Sale()
      ..saleType = SaleType.cash
      ..bikeId = bike.id
      ..customerId = customer.id
      ..totalAmount = 1
      ..receivedAmount = 1;
    await env.isar.writeTxn(() => env.isar.sales.put(cashSale));
    Witness w(int contractId) => Witness()
      ..fullName = 'W'
      ..cnicNumber = '1'
      ..phoneNumber = '2'
      ..cnicFrontFilename = 'w.jpg'
      ..contractId = contractId;
    await env.isar.writeTxn(() => env.isar.witness.putAll([w(contract.id), w(-cashSale.id)]));

    final ws = (await snapshot()).where((r) => r.type == 'witness').toList();
    expect(ws.map((r) => (r.data['contractUid'], r.data['saleUid'])),
        unorderedEquals([(contract.uid, null), (null, cashSale.uid)]));
    expect(ws.every((r) => !r.data.containsKey('cnicFrontFilename')), isTrue);
  });

  test('a sale points to bike, customer and contract by uid', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer);
    final sale = (await snapshot()).singleWhere((r) => r.type == 'sale');
    expect(sale.data['bikeUid'], bike.uid);
    expect(sale.data['customerUid'], customer.uid);
    expect(sale.data['contractUid'], contract.uid);
    expect(sale.data['saleType'], 'installment');
  });

  test('contract and sale records carry number = the local id', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final contract = await env.addContract(bike: bike, customer: customer);
    final all = await snapshot();
    final c = all.singleWhere((r) => r.type == 'contract');
    final s = all.singleWhere((r) => r.type == 'sale');
    expect(c.data['number'], contract.id);
    final sale = await env.isar.sales.where().findFirst();
    expect(s.data['number'], sale!.id);
  });

  test('a purchase batch points to its supplier; an investment row to what it paid for', () async {
    final supplier = Supplier()
      ..name = 'Atlas'
      ..cnic = ''
      ..phone = ''
      ..profilePicFilename = 'p.jpg';
    final batch = PurchaseBatch()
      ..purchaseDate = DateTime(2026, 11, 2)
      ..totalAmount = 300000
      ..totalUnits = 2
      ..billImageFilename = 'inv.jpg';
    final expense = Expense()
      ..category = 'Rent'
      ..amount = 2500
      ..date = DateTime(2026, 12, 1);
    await env.isar.writeTxn(() async {
      await env.isar.suppliers.put(supplier);
      await env.isar.purchaseBatchs.put(batch);
      batch.supplier.value = supplier;
      await batch.supplier.save();
      await env.isar.expenses.put(expense);
      await env.isar.investments.put(Investment()
        ..amount = 2500
        ..date = DateTime(2026, 12, 1)
        ..type = InvestmentTypeEnum.withdrawal
        ..category = InvestmentCategoryEnum.expense
        ..expenseId = expense.id
        ..purchaseBatchId = batch.id
        ..returnPersonal = 2500);
    });

    final all = await snapshot();
    final b = all.singleWhere((r) => r.type == 'batch');
    expect(b.data['supplierUid'], supplier.uid);
    expect(b.data['totalAmountPaisa'], 30000000);
    expect(b.data.containsKey('billImageFilename'), isFalse);
    expect(all.singleWhere((r) => r.type == 'supplier').data, {'name': 'Atlas', 'cnic': '', 'phone': ''});
    final i = all.singleWhere((r) => r.type == 'investment');
    expect(i.data['expenseUid'], expense.uid);
    expect(i.data['purchaseBatchUid'], batch.uid);
    expect(i.data['bikeUid'], isNull);
    expect(i.data['returnPersonalPaisa'], 250000);
    expect((i.data['type'], i.data['category']), ('withdrawal', 'expense'));
    expect(all.singleWhere((r) => r.type == 'expense').data['amountPaisa'], 250000);
  });

  test('settings: only what the phone shows, never PC paths', () async {
    await env.isar.writeTxn(() => env.isar.appSettings.put(AppSettings()
      ..showroomName = 'Ali Motors'
      ..showroomPhone = '0300'
      ..ownerName = 'Ali'
      ..showroomLogoPath = r'C:\x\logo.png'
      ..ownerProfilePicPath = r'C:\x\me.png'
      ..pdfDownloadLocation = r'C:\pdf'));
    final s = await one('settings');
    expect(s.data['showroomName'], 'Ali Motors');
    expect(s.data['ownerName'], 'Ali');
    expect(jsonEncode(s.data), isNot(contains(r'C:\')));
  });

  test('users and passwords are never published', () async {
    await env.isar.writeTxn(() => env.isar.users.put(User()
      ..username = 'admin'
      ..displayName = 'Admin'
      ..passwordHash = 'v3\$secret'));
    await env.addBike();
    final all = await snapshot();
    expect(all.map((r) => r.type), ['bike']);
    expect(jsonEncode(all.map((r) => r.data).toList()), isNot(contains('secret')));
  });

  test('a reference to a row that is gone becomes null instead of failing', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    await env.addContract(bike: bike, customer: customer);
    await env.isar.writeTxn(() => env.isar.bikes.delete(bike.id));
    final c = await one('contract');
    expect(c.data['bikeUid'], isNull);
    expect(c.data['customerUid'], customer.uid);
  });

  test('every record is plain JSON and comes out the same twice', () async {
    final bike = await env.addBike();
    await env.addContract(bike: bike, customer: await env.addCustomer());
    final a = await snapshot();
    final b = await snapshot();
    String dump(List<SyncRecord> rs) =>
        jsonEncode([for (final r in rs) [r.type, r.uid, r.branchId, r.deleted, r.data]]);
    expect(dump(a), dump(b));
    expect(jsonDecode(jsonEncode(a.map((r) => r.data).toList())), a.map((r) => r.data).toList());
  });

  test('paisa are rounded, not cut (0.1 + 0.2 rupees is 30 paisa)', () async {
    await env.isar.writeTxn(() => env.isar.expenses.put(Expense()
      ..category = 'Tea'
      ..amount = 0.1 + 0.2
      ..date = DateTime(2026, 12, 1)));
    expect((await one('expense')).data['amountPaisa'], 30);
  });

  test('a cancelled tax receipt keeps its own sale when the local sale id is used again', () async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    Sale sale() => Sale()
      ..saleType = SaleType.cash
      ..bikeId = bike.id
      ..customerId = customer.id
      ..totalAmount = 1
      ..receivedAmount = 1;
    SaleTaxRecord receipt(Sale s, String number, {String saleUid = ''}) => SaleTaxRecord()
      ..saleId = s.id
      ..saleUid = saleUid
      ..receiptNumber = number
      ..cancelledAt = DateTime(2026, 12, 2);
    final first = sale();
    await env.isar.writeTxn(() => env.isar.sales.put(first));
    final firstUid = first.uid;
    await env.isar.writeTxn(() async {
      await env.isar.saleTaxRecords.put(receipt(first, 'S-1', saleUid: firstUid));
      await env.isar.saleTaxRecords.put(receipt(first, 'OLD-1')); // written before saleUid existed
      await env.isar.sales.delete(first.id);
    });
    final reused = sale()..id = first.id; // Isar may give the same id again
    await env.isar.writeTxn(() => env.isar.sales.put(reused));

    final taxes = {for (final r in (await snapshot()).where((r) => r.type == 'taxRecord')) r.data['receiptNumber']: r};
    expect(taxes['S-1']!.data['saleUid'], firstUid);
    expect(taxes['OLD-1']!.data['saleUid'], isNull, reason: 'a cancelled legacy receipt cannot know its sale');
    expect(taxes.values.every((r) => !r.data.containsKey('saleId')), isTrue);
  });

  group('changes (publish on each change)', () {
    Future<int> count(Future<void> Function() write) async {
      var n = 0;
      final sub = CloudRecords.changes(env.isar).listen((_) => n++);
      await write();
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();
      return n;
    }

    test('a write to a synced table is a change', () async {
      expect(await count(() => env.addBike(engine: 'E9', chassis: 'C9')), greaterThan(0));
      expect(
          await count(() => env.isar.writeTxn(() => env.isar.expenses.put(Expense()
            ..category = 'Rent'
            ..amount = 100
            ..date = DateTime(2026, 12, 6)))),
          greaterThan(0));
    });

    test("the publisher's own bookkeeping and the users are not (no endless loop)", () async {
      expect(
          await count(() => env.isar.writeTxn(() async {
                await env.isar.publishedRecords.put(PublishedRecord.of(
                    key: 'bike/x', type: 'bike', uid: 'x', branchId: 'b', hash: 'h', deleted: false));
                await env.isar.users.put(User()
                  ..username = 'x'
                  ..passwordHash = 'y'
                  ..displayName = 'X');
              })),
          0);
    });
  });
}
// Authored by: Moazzam Samoo
