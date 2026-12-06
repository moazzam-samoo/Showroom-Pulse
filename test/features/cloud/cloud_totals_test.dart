import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_sync/showroom_sync.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/sales_tax.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_totals.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/sync/domain/cloud_records.dart';

import '../../helpers/test_env.dart';

/// Go Online step "Upload & check" (plan §4.6): the owner sees the PC's own
/// figures next to the same figures worked out from what reached the cloud.
void main() {
  late TestEnv env;
  late InvestmentService invest;

  setUp(() async {
    env = await TestEnv.create();
    invest = InvestmentService();
  });
  tearDown(() => env.dispose());

  /// A small showroom: stock, a sold bike, two contracts, capital, tax.
  Future<void> seed() async {
    await invest.addCapitalInvestment(amount: 500000, date: DateTime(2026, 1, 1));
    await invest.addCapitalInvestment(
        amount: 200000.55, date: DateTime(2026, 1, 1), category: InvestmentCategoryEnum.partnership);
    final b1 = await env.addBike(engine: 'E1', chassis: 'C1', purchase: 100000);
    await env.addBike(engine: 'E2', chassis: 'C2');
    final sold = await env.addBike(engine: 'E3', chassis: 'C3', status: BikeStatusEnum.installment);
    final done = await env.addBike(engine: 'E4', chassis: 'C4', status: BikeStatusEnum.installment);
    b1
      ..fundedByPersonal = 80000.33
      ..fundedByPartnership = 19999.67;
    await env.isar.writeTxn(() => env.isar.bikes.put(b1));
    final c = await env.addCustomer();
    final open = await env.addContract(bike: sold, customer: c, total: 130000.10, down: 10000);
    open.totalPaid = 40000.05;
    await env.addContract(bike: done, customer: c, status: ContractStatusEnum.completed);
    await env.isar.writeTxn(() async {
      await env.isar.installmentContracts.put(open);
      await env.isar.saleTaxRecords.putAll([
        SaleTaxRecord()
          ..saleId = 1
          ..receiptNumber = 'R-1'
          ..lines = [
            SaleTaxLine()
              ..name = 'GST'
              ..amountPaisa = 1800000
          ],
        SaleTaxRecord()
          ..saleId = 2
          ..receiptNumber = 'R-2'
          ..cancelledAt = DateTime(2026, 2, 1)
          ..lines = [
            SaleTaxLine()
              ..name = 'GST'
              ..amountPaisa = 900000
          ],
      ]);
      await env.isar.taxRemittances.put(TaxRemittance()..amountPaisa = 500000);
    });
    await invest.recordWithdrawal(
        amount: 1000, date: DateTime(2026, 3, 1), category: InvestmentCategoryEnum.personalCapital, deductPersonal: 1000);
  }

  test('what is in the cloud gives the same figures as the PC', () async {
    await seed();
    final pc = await CloudTotals.ofPc(env.isar, invest);
    final cloud = CloudTotals.fromRecords(await CloudRecords.snapshot(env.isar));

    expect(pc.bikesInStock, 2);
    expect(pc.openContracts, 1);
    expect(pc.outstandingPaisa, 9000005);
    expect(pc.taxDuePaisa, 1300000, reason: '18,000 collected, 9,000 cancelled out, 5,000 paid');
    expect(pc.poolsPaisa['personalCapital'], 50000000 - 8000033 - 100000);
    expect(pc.poolsPaisa['partnership'], 20000055 - 1999967);

    final rows = CloudTotals.compare(pc, cloud);
    expect(rows.every((r) => r.matches), isTrue, reason: rows.where((r) => !r.matches).join('\n'));
    expect(rows.map((r) => r.label), [
      'Bikes in stock',
      'Open installment contracts',
      'Outstanding installments',
      'Cash: Personal',
      'Cash: Partnership',
      'Cash: Other',
      'Cash: Loan',
      'Sales tax due',
    ]);
  });

  test('a record that did not reach the cloud shows as a difference', () async {
    await seed();
    final pc = await CloudTotals.ofPc(env.isar, invest);
    final records = await CloudRecords.snapshot(env.isar);
    final lost = records.where((r) => r.type != 'bike' || r.data['engineNumber'] != 'E2');
    final rows = CloudTotals.compare(pc, CloudTotals.fromRecords(lost));
    expect(rows.where((r) => !r.matches).map((r) => r.label), ['Bikes in stock']);
  });

  test('deleted records (tombstones) do not count', () async {
    await seed();
    final records = await CloudRecords.snapshot(env.isar);
    final withTombstone = [
      ...records,
      const SyncRecord(type: 'bike', uid: 'gone', branchId: 'b', data: {'status': 'available'}, deleted: true),
    ];
    expect(CloudTotals.fromRecords(withTombstone).bikesInStock, 2);
  });

  test('money must match to the paisa: one paisa off is a difference', () {
    const a = CloudTotals(
        bikesInStock: 0, openContracts: 0, outstandingPaisa: 1000, poolsPaisa: {}, taxDuePaisa: 0);
    const b = CloudTotals(
        bikesInStock: 0, openContracts: 0, outstandingPaisa: 1001, poolsPaisa: {}, taxDuePaisa: 0);
    expect(CloudTotals.compare(a, a).every((r) => r.matches), isTrue);
    expect(CloudTotals.compare(a, b).where((r) => !r.matches).single.label, 'Outstanding installments');
  });

  test('fractions of a paisa on many rows: the PC rounds each row as the cloud does, so they match exactly',
      () async {
    for (var i = 0; i < 3; i++) {
      await invest.addCapitalInvestment(amount: 1000.004, date: DateTime(2026, 1, 1));
    }
    final c = await env.addCustomer();
    for (var i = 0; i < 3; i++) {
      final bike = await env.addBike(engine: 'F$i', chassis: 'G$i', status: BikeStatusEnum.installment);
      final k = await env.addContract(bike: bike, customer: c, total: 1000.004, down: 0);
      k.totalPaid = 0;
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(k));
    }
    final pc = await CloudTotals.ofPc(env.isar, invest);
    final rows = CloudTotals.compare(pc, CloudTotals.fromRecords(await CloudRecords.snapshot(env.isar)));
    expect(rows.every((r) => r.matches), isTrue, reason: rows.where((r) => !r.matches).join('; '));
    expect(pc.outstandingPaisa, 300000);
    expect(pc.poolsPaisa['personalCapital'], 300000);
  });

  test('an empty showroom matches an empty cloud', () async {
    final rows = CloudTotals.compare(
        await CloudTotals.ofPc(env.isar, invest), CloudTotals.fromRecords(const []));
    expect(rows.every((r) => r.matches), isTrue);
  });
}
// Authored by: Moazzam Samoo
