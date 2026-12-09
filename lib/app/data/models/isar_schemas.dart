import 'package:isar_community/isar.dart';

import 'app_settings.dart';
import 'bike.dart';
import 'customer.dart';
import 'expense.dart';
import 'installment_contract.dart';
import 'investment.dart';
import 'payment.dart';
import 'purchase_batch.dart';
import 'sale.dart';
import 'sales_tax.dart';
import 'publish_state.dart';
import 'supplier.dart';
import 'user.dart';
import 'witness.dart';

/// The live database and backup validation must open the same collections.
const allSchemas = <CollectionSchema>[
  BikeSchema,
  CustomerSchema,
  InstallmentContractSchema,
  PaymentSchema,
  WitnessSchema,
  UserSchema,
  AppSettingsSchema,
  SupplierSchema,
  PurchaseBatchSchema,
  SaleSchema,
  ExpenseSchema,
  InvestmentSchema,
  TaxConfigSchema,
  SaleTaxRecordSchema,
  TaxRemittanceSchema,
  PublishStateSchema,
  PublishedRecordSchema,
];

// Authored by: Moazzam Samoo
