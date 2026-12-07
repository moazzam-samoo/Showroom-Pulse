import 'package:flutter/material.dart';

import '../../data/models/pdf_document_spec.dart';
import '../../features/alerts/alerts_screen.dart';
import '../../features/customers/customer_profile_screen.dart';
import '../../features/customers/customers_screen.dart';
import '../../features/installments/contract_detail_screen.dart';
import '../../features/installments/installments_screen.dart';
import '../../features/investment/investment_screen.dart';
import '../../features/pdf/pdf_preview_screen.dart';
import '../../features/settings/account_privacy_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/stock/bike_detail_screen.dart';
import '../../features/stock/stock_screen.dart';
import '../../state/app_state_scope.dart';
import '../utils/sp_motion.dart';

abstract final class SpWorkspaceNavigator {
  static Future<void> openAlerts(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const AlertsScreen(),
      ),
    );
  }

  static Future<void> openStock(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const StockScreen(),
      ),
    );
  }

  static Future<void> openBikeDetail(
    BuildContext context, {
    required String bikeUid,
  }) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => BikeDetailScreen(bikeUid: bikeUid),
      ),
    );
  }

  static Future<void> openInstallments(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const InstallmentsScreen(),
      ),
    );
  }

  static Future<void> openContractDetail(
    BuildContext context, {
    required String contractUid,
  }) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => ContractDetailScreen(contractUid: contractUid),
      ),
    );
  }

  static Future<void> openCustomers(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const CustomersScreen(),
      ),
    );
  }

  static Future<void> openCustomerProfile(
    BuildContext context, {
    required String customerUid,
  }) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => CustomerProfileScreen(customerUid: customerUid),
      ),
    );
  }

  static Future<void> openInvestment(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const InvestmentScreen(),
      ),
    );
  }

  static Future<void> openSettings(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const SettingsScreen(),
      ),
    );
  }

  static Future<void> openAccountPrivacy(BuildContext context) {
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => const AccountPrivacyScreen(),
      ),
    );
  }

  static Future<void> openPdfPreview(
    BuildContext context, {
    required PdfDocumentSpec spec,
  }) {
    AppStateScope.read(context).resetMockPdfSave();
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => PdfPreviewScreen(spec: spec),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
