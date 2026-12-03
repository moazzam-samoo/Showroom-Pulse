import 'package:isar/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/investment.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/data/models/witness.dart';

/// Fully undoes [sale]. Must be called inside an Isar write transaction.
///
/// - the bike goes back to `available` (sold date and customer papers reset)
/// - an installment sale's contract, payments and witnesses are removed
/// - every Investment revenue row of this sale is removed (matched by
///   `saleId` / `installmentContractId`, never by description text)
/// - the sale record is deleted
Future<void> reverseSaleInTxn(Isar isar, Sale sale) async {
  final bike = await isar.bikes.get(sale.bikeId);
  if (bike != null) {
    bike
      ..status = BikeStatusEnum.available
      ..dateSold = null
      ..isCustomerPapersDelivered = false
      ..customerPapersPromisedDate = null;
    await isar.bikes.put(bike);
  }

  final contractId = sale.installmentContractId;
  if (sale.saleType == SaleType.installment && contractId != null) {
    await isar.witness.filter().contractIdEqualTo(contractId).deleteAll();
    await isar.payments.filter().contractIdEqualTo(contractId).deleteAll();
    await isar.investments
        .filter()
        .installmentContractIdEqualTo(contractId)
        .deleteAll();
    await isar.installmentContracts.delete(contractId);
  } else {
    await isar.witness.filter().contractIdEqualTo(-sale.id).deleteAll();
    // Older versions also wrote a "Full Cash Payment" row (contractId 0,
    // no sale reference). Match it by amount and the moment of the sale.
    await isar.payments
        .filter()
        .contractIdEqualTo(0)
        .isDownPaymentEqualTo(false)
        .amountBetween(sale.receivedAmount - 0.5, sale.receivedAmount + 0.5)
        .paymentDateBetween(
          sale.saleDate.subtract(const Duration(minutes: 1)),
          sale.saleDate.add(const Duration(minutes: 1)),
        )
        .deleteAll();
  }

  await isar.investments.filter().saleIdEqualTo(sale.id).deleteAll();
  // Older cash-sale revenue rows were written without a saleId.
  if (sale.saleType == SaleType.cash) {
    await isar.investments
        .filter()
        .typeEqualTo(InvestmentTypeEnum.bikeSale)
        .bikeIdEqualTo(sale.bikeId)
        .saleIdIsNull()
        .deleteAll();
  }

  await isar.sales.delete(sale.id);
}

// Authored by: Moazzam Samoo
