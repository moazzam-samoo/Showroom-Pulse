import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:isar/isar.dart';
import 'package:tahir_showroom/app/core/utils/installment_schedule.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/customer.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/investment/domain/investment_service.dart';
import 'package:tahir_showroom/app/features/investment/presentation/controllers/investment_controller.dart';

import 'package:tahir_showroom/app/core/services/isar_service.dart';

/// Repository for managing installment contracts and payments.
///
/// Due dates and statuses come from [InstallmentSchedule]; this class never
/// derives them from the payment date.
class InstallmentRepository {
  Isar get _isar => Get.find<IsarService>().isar;

  InstallmentRepository();

  static const _openStatuses = [
    ContractStatusEnum.active,
    ContractStatusEnum.partiallyPaid,
    ContractStatusEnum.overdue,
  ];

  // ==================== CONTRACT QUERIES ====================

  /// Get all active installment contracts
  Future<List<InstallmentContract>> getActiveContracts() async {
    return await _isar.installmentContracts
        .filter()
        .anyOf(_openStatuses, (q, s) => q.statusEqualTo(s))
        .findAll();
  }

  /// Get ALL contracts (active + completed + defaulted)
  Future<List<InstallmentContract>> getAllContracts() async {
    return await _isar.installmentContracts.where().findAll();
  }

  /// Get contracts by status
  Future<List<InstallmentContract>> getContractsByStatus(ContractStatusEnum status) async {
    return await _isar.installmentContracts
        .filter()
        .statusEqualTo(status)
        .findAll();
  }

  /// Open contracts whose next due date falls within the next [days] days.
  Future<List<InstallmentContract>> getContractsDueSoon(int days, {DateTime? now}) async {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final deadline = today.add(Duration(days: days + 1));

    return await _isar.installmentContracts
        .filter()
        .nextDueDateIsNotNull()
        .nextDueDateBetween(today, deadline, includeUpper: false)
        .group((q) => q.anyOf(_openStatuses, (q, s) => q.statusEqualTo(s)))
        .findAll();
  }

  /// Open contracts (active, partially paid or overdue) whose next
  /// installment is overdue or due within [days] days.
  Future<List<InstallmentContract>> getUpcomingOrOverdue(int days, {DateTime? now}) async {
    now ??= DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final limit = today.add(Duration(days: days + 1));
    return await _isar.installmentContracts
        .filter()
        .nextDueDateLessThan(limit)
        .group((q) => q.anyOf(_openStatuses, (q, s) => q.statusEqualTo(s)))
        .findAll();
  }

  /// Get overdue contracts
  Future<List<InstallmentContract>> getOverdueContracts() async {
    final now = DateTime.now();

    return await _isar.installmentContracts
        .filter()
        .nextDueDateIsNotNull()
        .nextDueDateLessThan(now)
        .not()
        .statusEqualTo(ContractStatusEnum.completed)
        .not()
        .statusEqualTo(ContractStatusEnum.defaulted)
        .findAll();
  }

  /// Get contract by ID
  Future<InstallmentContract?> getContractById(int id) async {
    return await _isar.installmentContracts.get(id);
  }

  // ==================== PAYMENT QUERIES ====================

  /// Get all payments for a contract
  Future<List<Payment>> getPaymentsForContract(int contractId) async {
    return await _isar.payments
        .filter()
        .contractIdEqualTo(contractId)
        .sortByPaymentDateDesc()
        .findAll();
  }

  /// Get total payments count for a contract
  Future<int> getPaymentsCount(int contractId) async {
    return await _isar.payments
        .filter()
        .contractIdEqualTo(contractId)
        .count();
  }

  // ==================== CUSTOMER & BIKE DATA ====================

  /// Get customer for a contract
  Future<Customer?> getCustomerForContract(InstallmentContract contract) async {
    return await _isar.customers.get(contract.customerId);
  }

  /// Get bike for a contract
  Future<Bike?> getBikeForContract(InstallmentContract contract) async {
    return await _isar.bikes.get(contract.bikeId);
  }

  // ==================== PAYMENT RECORDING ====================

  /// Applies schedule-derived fields (next due date, status, completion).
  void _applySchedule(InstallmentContract contract, DateTime now) {
    final status = InstallmentSchedule.statusFor(contract, now);
    contract.status = status;
    if (status == ContractStatusEnum.completed) {
      contract.nextDueDate = null;
    } else {
      contract.nextDueDate = InstallmentSchedule.nextDueDate(contract);
    }
  }

  /// Record a new installment payment for a contract.
  ///
  /// Throws [ArgumentError] when the amount is not positive or exceeds the
  /// outstanding balance.
  Future<void> recordPayment({
    required int contractId,
    required double amount,
    required PaymentMethod method,
    String? collectorName,
    String? notes,
    DateTime? paymentDate,
  }) async {
    final existing = await _isar.installmentContracts.get(contractId);
    if (existing == null) {
      throw ArgumentError('Contract #$contractId not found');
    }
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Payment must be greater than zero');
    }
    if (amount > existing.remainingBalance + 0.5) {
      throw ArgumentError.value(
        amount,
        'amount',
        'Payment is more than the remaining balance (${existing.remainingBalance.toStringAsFixed(0)})',
      );
    }

    await _isar.writeTxn(() async {
      final payment = Payment()
        ..contractId = contractId
        ..amount = amount
        ..method = method
        ..collectorName = collectorName
        ..notes = notes
        ..paymentDate = paymentDate ?? DateTime.now();
      await _isar.payments.put(payment);

      final contract = (await _isar.installmentContracts.get(contractId))!;
      final previousTotalPaid = contract.totalPaid;
      contract.totalPaid += amount;
      contract.paymentsMade += 1;
      contract.lastPaymentDate = payment.paymentDate;
      _applySchedule(contract, DateTime.now());
      if (contract.status == ContractStatusEnum.completed) {
        contract.months = contract.paymentsMade; // early completion
      }
      await _isar.installmentContracts.put(contract);

      // === INVESTMENT TRACKING: Record installment payment revenue ===
      if (Get.isRegistered<InvestmentService>()) {
        try {
          final investmentService = Get.find<InvestmentService>();
          final bike = await _isar.bikes.get(contract.bikeId);
          await investmentService.recordInstallmentPaymentRevenue(
            contractId: contractId,
            amount: amount,
            bikeId: contract.bikeId,
            previousTotalPaid: previousTotalPaid,
            purchasePrice: bike?.purchasePrice ?? 0.0,
            description: bike != null
                ? 'Monthly Payment — ${bike.model} ${bike.brand}'
                : 'Monthly Payment — Contract #$contractId',
            inTransaction: true,
          );
        } catch (e) {
          debugPrint('InvestmentService payment recording warning: $e');
        }
      }
    });

    _refreshInvestmentKPIs();
  }

  /// Admin manually completes a contract (Paid vs Waived)
  Future<void> adminCompleteContract({
    required int contractId,
    required bool allPaymentReceived,
  }) async {
    await _isar.writeTxn(() async {
      final contract = await _isar.installmentContracts.get(contractId);
      if (contract == null) return;

      final previousTotalPaid = contract.totalPaid;

      if (allPaymentReceived) {
        // Record remaining as a final payment
        final remaining = contract.totalAmount - contract.totalPaid;
        if (remaining > 0) {
          final payment = Payment()
            ..contractId = contractId
            ..amount = remaining
            ..method = PaymentMethod.cash
            ..notes = 'Final payment (Admin completed)'
            ..paymentDate = DateTime.now();
          await _isar.payments.put(payment);
          contract.totalPaid = contract.totalAmount;
          contract.paymentsMade += 1;

          // === INVESTMENT TRACKING: Record final payment as revenue ===
          if (Get.isRegistered<InvestmentService>()) {
            try {
              final investmentService = Get.find<InvestmentService>();
              final bike = await _isar.bikes.get(contract.bikeId);
              await investmentService.recordInstallmentPaymentRevenue(
                contractId: contractId,
                amount: remaining,
                bikeId: contract.bikeId,
                previousTotalPaid: previousTotalPaid,
                purchasePrice: bike?.purchasePrice ?? 0.0,
                description: bike != null
                    ? 'Final Payment (Admin) — ${bike.model} ${bike.brand}'
                    : 'Final Payment (Admin) — Contract #$contractId',
                inTransaction: true,
              );
            } catch (e) {
              debugPrint('InvestmentService admin-complete revenue recording warning: $e');
            }
          }
        }
      } else {
        // Waive remaining → don't add to revenue
        contract.isWaived = true;
      }

      contract.status = ContractStatusEnum.completed;
      contract.months = contract.paymentsMade;
      contract.nextDueDate = null;
      contract.lastPaymentDate = DateTime.now();

      await _isar.installmentContracts.put(contract);
    });

    _refreshInvestmentKPIs();
  }

  /// Lowers the outstanding balance to [newRemainingAmount] and spreads it
  /// evenly over the installments that are still owed.
  Future<void> applyDiscountToContract({
    required int contractId,
    required double newRemainingAmount,
  }) async {
    final contract = await _isar.installmentContracts.get(contractId);
    if (contract == null) {
      throw ArgumentError('Contract #$contractId not found');
    }
    final currentRemaining = contract.remainingBalance;
    if (newRemainingAmount < 0 || newRemainingAmount >= currentRemaining) {
      throw ArgumentError.value(
        newRemainingAmount,
        'newRemainingAmount',
        'New balance must be lower than the current balance',
      );
    }

    final installmentsLeft = InstallmentSchedule.remainingInstallments(contract);
    final discount = currentRemaining - newRemainingAmount;

    await _isar.writeTxn(() async {
      contract.discountAmount += discount;
      contract.totalAmount -= discount;
      contract.monthlyEMI = installmentsLeft > 0
          ? newRemainingAmount / installmentsLeft
          : newRemainingAmount;
      _applySchedule(contract, DateTime.now());
      await _isar.installmentContracts.put(contract);
    });

    // Future Profit is tied to totalAmount
    _refreshInvestmentKPIs();
  }

  // ==================== STATUS UPDATES ====================

  /// Update contract status
  Future<void> updateContractStatus(int contractId, ContractStatusEnum status) async {
    await _isar.writeTxn(() async {
      final contract = await _isar.installmentContracts.get(contractId);
      if (contract != null) {
        contract.status = status;
        await _isar.installmentContracts.put(contract);
      }
    });
  }

  /// Re-derives the status of every open contract: late ones become
  /// `overdue`, paid-up ones go back to `partiallyPaid`/`active`.
  Future<void> updateOverdueContracts({DateTime? now}) async {
    now ??= DateTime.now();
    final open = await getActiveContracts();
    final changed = <InstallmentContract>[];
    for (final c in open) {
      final status = InstallmentSchedule.statusFor(c, now);
      if (status != c.status) {
        c.status = status;
        if (status == ContractStatusEnum.completed) c.nextDueDate = null;
        changed.add(c);
      }
    }
    if (changed.isEmpty) return;
    await _isar.writeTxn(() => _isar.installmentContracts.putAll(changed));
  }

  // ==================== DATA REPAIR ====================

  /// Repairs legacy data. Safe to run repeatedly: it only re-derives values
  /// from the payment records and never rewrites totals or EMIs.
  Future<void> repairLegacyData() async {
    debugPrint('Starting Legacy Data Repair...');
    try {
      await _isar.writeTxn(() async {
        final allContracts = await _isar.installmentContracts.where().findAll();

        int fixedCount = 0;

        for (final contract in allContracts) {
          // 0 down payment on contracts created before March 2025 was a bug
          // (0 down payment is a valid business case for newer contracts).
          if (contract.downPayment <= 0 && contract.contractDate.isBefore(DateTime(2025, 3, 1))) {
            final payments = await _isar.payments
                .filter()
                .contractIdEqualTo(contract.id)
                .sortByPaymentDate()
                .findAll();

            final validPayment = payments.firstWhereOrNull((p) => p.amount > 0);
            if (validPayment != null) {
              contract.downPayment = validPayment.amount;
              await _isar.installmentContracts.put(contract);
              fixedCount++;

              if (!validPayment.isDownPayment) {
                validPayment.isDownPayment = true;
                if (validPayment.notes == null || validPayment.notes!.isEmpty || validPayment.notes == 'Purchase') {
                  validPayment.notes = 'Down Payment (Repaired)';
                }
                await _isar.payments.put(validPayment);
              }
            }
          }
        }

        // Undo the above on newer 0-down plans that an older version hijacked
        final accidentalRepairs = await _isar.payments
            .filter()
            .notesEqualTo('Down Payment (Repaired)')
            .findAll();

        for (final payment in accidentalRepairs) {
          final contract = await _isar.installmentContracts.get(payment.contractId);
          if (contract != null && contract.contractDate.isAfter(DateTime(2025, 3, 1))) {
            payment.isDownPayment = false;
            payment.notes = 'Restored Payment';
            contract.downPayment = 0;
            await _isar.payments.put(payment);
            await _isar.installmentContracts.put(contract);
          }
        }

        debugPrint('Legacy Repair Complete. Fixed $fixedCount contracts.');
      });

      await reconcileContracts();
    } catch (e) {
      debugPrint('Error in legacy repair: $e');
    }
  }

  /// Re-derives totalPaid / paymentsMade from the payment records and the
  /// due date / status from the schedule for every open contract.
  Future<void> reconcileContracts({DateTime? now}) async {
    now ??= DateTime.now();
    final contracts = await getActiveContracts();
    final changed = <InstallmentContract>[];

    for (final contract in contracts) {
      final payments = await _isar.payments
          .filter()
          .contractIdEqualTo(contract.id)
          .findAll();
      if (payments.isEmpty) continue; // nothing to reconcile against

      final paid = payments.fold<double>(0, (sum, p) => sum + p.amount);
      final made = payments.where((p) => !p.isDownPayment).length;
      final oldDue = contract.nextDueDate;
      final oldStatus = contract.status;
      final oldPaid = contract.totalPaid;
      final oldMade = contract.paymentsMade;

      contract.totalPaid = paid;
      contract.paymentsMade = made;
      _applySchedule(contract, now);
      if (contract.status == ContractStatusEnum.completed) {
        contract.months = contract.paymentsMade;
      }

      if (oldDue != contract.nextDueDate ||
          oldStatus != contract.status ||
          oldPaid != contract.totalPaid ||
          oldMade != contract.paymentsMade) {
        changed.add(contract);
      }
    }

    if (changed.isEmpty) return;
    await _isar.writeTxn(() => _isar.installmentContracts.putAll(changed));
    debugPrint('Reconciled ${changed.length} contracts.');
  }

  /// Refresh investment controller KPIs if registered
  void _refreshInvestmentKPIs() {
    if (Get.isRegistered<InvestmentController>()) {
      try {
        Get.find<InvestmentController>().loadInvestmentData();
      } catch (_) {}
    }
  }
}

// Authored by: Moazzam Samoo
