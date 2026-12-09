import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/features/installments/data/repositories/installment_repository.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;
  late InstallmentRepository repo;

  setUp(() async {
    env = await TestEnv.create();
    repo = InstallmentRepository();
  });

  tearDown(() => env.dispose());

  /// total 130,000 = down 10,000 + 12 x 10,000, first due 10 Feb 2026
  Future<InstallmentContract> newContract() async {
    final bike = await env.addBike();
    final customer = await env.addCustomer();
    final c = await env.addContract(bike: bike, customer: customer);
    await env.isar.writeTxn(() => env.isar.payments.put(Payment()
      ..contractId = c.id
      ..amount = 10000
      ..isDownPayment = true
      ..paymentDate = DateTime(2026, 1, 10)));
    return c;
  }

  Future<InstallmentContract> reload(int id) async =>
      (await env.isar.installmentContracts.get(id))!;

  group('recordPayment', () {
    test('a late payment keeps the schedule (no skipped month)', () async {
      final c = await newContract();

      await repo.recordPayment(
        contractId: c.id,
        amount: 10000,
        method: PaymentMethod.cash,
        paymentDate: DateTime(2026, 4, 5),
      );

      final r = await reload(c.id);
      expect(r.nextDueDate, DateTime(2026, 3, 10));
      expect(r.totalPaid, 20000);
      expect(r.paymentsMade, 1);
    });

    test('the final payment completes the contract', () async {
      final c = await newContract();
      await repo.recordPayment(contractId: c.id, amount: 120000, method: PaymentMethod.cash);

      final r = await reload(c.id);
      expect(r.status, ContractStatusEnum.completed);
      expect(r.nextDueDate, isNull);
    });

    test('rejects zero, negative and over-payment', () async {
      final c = await newContract();
      for (final amount in [0.0, -5.0, 120001.0]) {
        await expectLater(
          repo.recordPayment(contractId: c.id, amount: amount, method: PaymentMethod.cash),
          throwsArgumentError,
          reason: 'amount $amount',
        );
      }
      expect((await reload(c.id)).totalPaid, 10000);
      expect(await env.isar.payments.count(), 1);
    });

    test('two payments at the SAME time cannot pay more than the balance', () async {
      final c = await newContract(); // 120,000 left

      final results = await Future.wait([
        repo
            .recordPayment(contractId: c.id, amount: 70000, method: PaymentMethod.cash)
            .then((_) => 'ok')
            .catchError((Object e) => e is ArgumentError ? 'refused' : 'other: $e'),
        repo
            .recordPayment(contractId: c.id, amount: 70000, method: PaymentMethod.cash)
            .then((_) => 'ok')
            .catchError((Object e) => e is ArgumentError ? 'refused' : 'other: $e'),
      ]);

      expect(results..sort(), ['ok', 'refused']);
      final r = await reload(c.id);
      expect(r.totalPaid, 80000);
      expect(await env.isar.payments.count(), 2); // down payment + one
    });

    test('revenue is recorded even when InvestmentService was never opened', () async {
      final c = await newContract();
      expect(Get.isRegistered<InvestmentService>(), isFalse);

      await repo.recordPayment(contractId: c.id, amount: 10000, method: PaymentMethod.cash);

      final rows = await env.isar.investments
          .filter()
          .typeEqualTo(InvestmentTypeEnum.installmentPayment)
          .findAll();
      expect(rows.single.amount, 10000);
      expect(rows.single.installmentContractId, c.id);
    });
  });

  group('applyDiscountToContract', () {
    test('lowers the balance and spreads it over the installments left', () async {
      final c = await newContract();
      await repo.recordPayment(contractId: c.id, amount: 40000, method: PaymentMethod.cash);

      // 8 installments left, balance 80,000 -> 72,000
      await repo.applyDiscountToContract(contractId: c.id, newRemainingAmount: 72000);

      final r = await reload(c.id);
      expect(r.remainingBalance, 72000);
      expect(r.discountAmount, 8000);
      expect(r.monthlyEMI, 9000);
      expect(r.nextDueDate, DateTime(2026, 6, 10));
    });

    test('the discount survives the legacy repair that runs on screen load', () async {
      final c = await newContract();
      await repo.recordPayment(contractId: c.id, amount: 50000, method: PaymentMethod.cash);
      // 7 left, 70,000 -> 65,000 => EMI 9,285.71 (not a multiple of 50)
      await repo.applyDiscountToContract(contractId: c.id, newRemainingAmount: 65000);
      final before = await reload(c.id);

      await repo.repairLegacyData();

      final after = await reload(c.id);
      expect(after.totalAmount, before.totalAmount);
      expect(after.monthlyEMI, before.monthlyEMI);
      expect(after.remainingBalance, 65000);
    });

    test('rejects a balance that is not lower than the current one', () async {
      final c = await newContract();
      await expectLater(
        repo.applyDiscountToContract(contractId: c.id, newRemainingAmount: 120000),
        throwsArgumentError,
      );
    });
  });

  group('repairLegacyData', () {
    test('does not change a healthy contract', () async {
      final c = await newContract();
      await repo.recordPayment(contractId: c.id, amount: 10000, method: PaymentMethod.cash);
      final before = await reload(c.id);

      await repo.repairLegacyData();

      final after = await reload(c.id);
      expect(after.totalAmount, before.totalAmount);
      expect(after.totalPaid, before.totalPaid);
      expect(after.paymentsMade, before.paymentsMade);
      expect(after.nextDueDate, before.nextDueDate);
    });

    test('recomputes the due date of contracts saved by the old payment-date logic', () async {
      final c = await newContract();
      await repo.recordPayment(contractId: c.id, amount: 10000, method: PaymentMethod.cash);
      final broken = await reload(c.id)
        ..nextDueDate = DateTime(2026, 9, 10); // old logic pushed it forward
      await env.isar.writeTxn(() => env.isar.installmentContracts.put(broken));

      await repo.repairLegacyData();

      expect((await reload(c.id)).nextDueDate, DateTime(2026, 3, 10));
    });
  });

  group('status queries', () {
    test('updateOverdueContracts marks late contracts and clears paid-up ones', () async {
      final late = await newContract();
      final now = DateTime(2026, 3, 1);

      await repo.updateOverdueContracts(now: now);
      expect((await reload(late.id)).status, ContractStatusEnum.overdue);

      await repo.recordPayment(contractId: late.id, amount: 20000, method: PaymentMethod.cash);
      await repo.updateOverdueContracts(now: now);
      expect((await reload(late.id)).status, ContractStatusEnum.partiallyPaid);
    });

    test('getContractsDueSoon only returns contracts due in the window', () async {
      final soon = await newContract(); // due 10 Feb
      final bike2 = await env.addBike(engine: 'E2', chassis: 'C2');
      final cust2 = await env.addCustomer(cnic: '35201-0000000-2');
      final later = await env.addContract(
        bike: bike2,
        customer: cust2,
        firstDueDate: DateTime(2026, 6, 1),
        status: ContractStatusEnum.partiallyPaid,
      );

      final result = await repo.getContractsDueSoon(7, now: DateTime(2026, 2, 5));

      expect(result.map((c) => c.id), [soon.id]);
      expect(result.map((c) => c.id), isNot(contains(later.id)));
    });
  });
}
