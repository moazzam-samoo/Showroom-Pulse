import 'package:flutter/material.dart';

import '../../data/models/pdf_document_spec.dart';
import '../../features/alerts/alerts_screen.dart';
import '../../features/customers/customer_profile_screen.dart';
import '../../features/customers/customers_screen.dart';
import '../../features/entry/coming_next_screen.dart';
import '../../features/installments/contract_detail_screen.dart';
import '../../features/installments/installments_screen.dart';
import '../../features/settings/account_privacy_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/stock/bike_detail_screen.dart';
import '../../features/stock/stock_screen.dart';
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
        builder: (_) => const ComingNextScreen(
          title: 'Investment & Capital',
          subtitle: 'Next in build order (44)',
          description:
              'Screen 44 Investment & Capital (read-only) will display pool balances and separate tax liability.',
        ),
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
    return Navigator.of(context).push<void>(
      SpMotion.route<void>(
        context,
        builder: (_) => ComingNextScreen(
          title: 'PDF Preview',
          subtitle: '${spec.title} · ${spec.periodLabel}',
          description:
              '${spec.showroomName} · ${spec.branchName} · ${spec.asOfLabel}. Full PDF Preview (P1) with mock Save/Share comes next.',
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
