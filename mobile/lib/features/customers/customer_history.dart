import 'package:showroom_domain/showroom_domain.dart';

import '../../data/fixtures/fixture_ledger_builder.dart';
import '../../data/models/contract_record.dart';
import '../../data/models/sale_record.dart';

class CustomerHistory {
  const CustomerHistory({required this.sales, required this.contracts});

  factory CustomerHistory.forCustomer(
          WorkspaceDataset dataset, String customerUid) =>
      CustomerHistory(
        sales: dataset.sales
            .where((sale) => sale.customerUid == customerUid)
            .toList(),
        contracts: dataset.contracts
            .where((contract) => contract.customerUid == customerUid)
            .toList(),
      );

  final List<SaleRecord> sales;
  final List<ContractRecord> contracts;

  Set<String> get bikeUids => {
        for (final sale in sales)
          if (sale.bikeUid.isNotEmpty) sale.bikeUid,
        for (final contract in contracts)
          if (contract.bikeUid.isNotEmpty) contract.bikeUid,
      };

  int activeRemainingPaisa(DateTime now) => contracts.fold(0, (sum, contract) {
        final status = contract.derivedStatus(now);
        return status == ContractStatusEnum.defaulted ||
                status == ContractStatusEnum.completed
            ? sum
            : sum + contract.remainingPaisa;
      });

  /// Mirrors the PC invoice history: issued gross totals for receipts, or
  /// the current contract amount for untaxed installment sales.
  int get businessValuePaisa {
    final unmatched = {
      for (final contract in contracts) contract.uid: contract
    };
    var total = 0;
    for (final sale in sales) {
      final contract = unmatched.remove(sale.contractUid);
      total += sale.taxPaisa != 0
          ? sale.netAmountPaisa + sale.taxPaisa
          : contract?.grossPaisa ?? sale.netAmountPaisa;
    }
    // Older incomplete histories can still have the contract and its value.
    return unmatched.values
        .fold(total, (sum, contract) => sum + contract.grossPaisa);
  }
}
// Authored by: Moazzam Samoo
