import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/features/sales/domain/sales_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  Future<InstallmentContract> contract(
    String engine, {
    required DateTime nextDue,
    ContractStatusEnum status = ContractStatusEnum.active,
  }) async {
    final bike = await env.addBike(engine: engine, chassis: 'C-$engine');
    final cust = await env.addCustomer(cnic: 'cnic-$engine');
    final c = await env.addContract(
      bike: bike,
      customer: cust,
      firstDueDate: nextDue,
      status: status,
    );
    return c;
  }

  group('InstallmentRepository.getUpcomingOrOverdue', () {
    test('includes partially paid and overdue contracts, not only "active"', () async {
      final now = DateTime(2026, 3, 10);
      final a = await contract('A', nextDue: DateTime(2026, 3, 12));
      final b = await contract('B', nextDue: DateTime(2026, 3, 14), status: ContractStatusEnum.partiallyPaid);
      final c = await contract('C', nextDue: DateTime(2026, 2, 1), status: ContractStatusEnum.overdue);
      await contract('D', nextDue: DateTime(2026, 5, 1), status: ContractStatusEnum.partiallyPaid);
      await contract('E', nextDue: DateTime(2026, 3, 11), status: ContractStatusEnum.completed);

      final result = await InstallmentRepository().getUpcomingOrOverdue(7, now: now);

      expect(result.map((x) => x.id).toSet(), {a.id, b.id, c.id});
    });
  });

  group('SalesService.calculateDashboardStats', () {
    test('overdue = open contracts whose next due date has passed', () async {
      await contract('A', nextDue: DateTime.now().subtract(const Duration(days: 3)),
          status: ContractStatusEnum.overdue);
      // first due date long gone but paid up to a future date
      final paidUp = await contract('B', nextDue: DateTime.now().add(const Duration(days: 20)),
          status: ContractStatusEnum.partiallyPaid);
      paidUp.firstDueDate = DateTime.now().subtract(const Duration(days: 90));
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(paidUp));

      final stats = await SalesService().calculateDashboardStats();

      expect(stats['overdueInstallments'], 1);
      expect(stats['activeContracts'], 2);
    });
  });

  group('revenue on track', () {
    test('compares the projected month with last month, not a fixed target', () async {
      final now = DateTime.now();
      final bike = await env.addBike(engine: 'R1', chassis: 'R1');
      final cust = await env.addCustomer(cnic: 'r1');
      await env.isar.writeTxn(() => env.isar.sales.put(Sale()
        ..saleDate = DateTime(now.year, now.month, 1, 9)
        ..saleType = SaleType.cash
        ..bikeId = bike.id
        ..customerId = cust.id
        ..totalAmount = 150000
        ..receivedAmount = 150000));

      final stats = await SalesService().calculateDashboardStats();
      // nothing sold last month -> any revenue this month is on track
      expect(stats['isRevenueOnTrack'], isTrue);
    });
  });

  group('SalesService.getStockAllocation', () {
    test('counts used bikes as pre-owned', () async {
      await env.addBike(engine: 'N1', chassis: 'N1');
      await env.addBike(engine: 'N2', chassis: 'N2');
      await env.addBike(engine: 'U1', chassis: 'U1', condition: BikeConditionEnum.usedBike);
      await env.addBike(engine: 'S1', chassis: 'S1', status: BikeStatusEnum.sold);

      final alloc = await SalesService().getStockAllocation();

      expect(alloc['newModelsCount'], 2);
      expect(alloc['preOwnedCount'], 1);
      expect(alloc['newModelsPercent'], closeTo(66.67, 0.01));
      expect(alloc['preOwnedPercent'], closeTo(33.33, 0.01));
    });

    test('empty stock gives zero percentages', () async {
      final alloc = await SalesService().getStockAllocation();
      expect(alloc['newModelsPercent'], 0.0);
      expect(alloc['preOwnedPercent'], 0.0);
    });
  });
}
