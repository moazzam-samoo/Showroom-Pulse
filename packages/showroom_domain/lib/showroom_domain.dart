/// Business rules of Showroom Pulse in plain Dart.
///
/// Shared by the Windows app, the mobile app and the server so that every
/// client computes installments, due dates, pool funding and sales tax the
/// same way. No Flutter, GetX or Isar imports (see test/purity_test.dart).
library showroom_domain;

export 'src/billing/cloud_billing.dart';
export 'src/billing/cloud_plan_state.dart';
export 'src/capital/capital_ledger.dart';
export 'src/capital/capital_pools.dart';
export 'src/installments/contract_enums.dart';
export 'src/installments/contract_terms.dart';
export 'src/installments/installment_calculator.dart';
export 'src/installments/installment_schedule.dart';
export 'src/tax/tax_calculator.dart';
export 'src/tax/tax_rules.dart';
// Authored by: Moazzam Samoo
