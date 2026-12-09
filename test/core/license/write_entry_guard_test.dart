import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/license/license_code_dialog.dart';
import 'package:tahir_showroom/app/core/license/license_notice.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/widgets/quick_actions.dart';
import 'package:tahir_showroom/app/features/inventory/presentation/widgets/add_bike_dialog.dart';

import '../../helpers/pump.dart';

/// In read-only mode a button that adds, edits or deletes records shows the
/// "license expired" notice at once, before any form opens.
void main() {
  LicenseCheck check(LicenseState state, {bool suspended = false}) => LicenseCheck(
        state,
        data: LicenseData(
          licenseId: 'L',
          showroom: 'Demo',
          devices: const ['PC'],
          plan: LicensePlan.offline,
          branches: 1,
          features: const [],
          issuedAt: DateTime.utc(2026),
          validUntil: DateTime.utc(2026, 11, 14),
          suspended: suspended,
        ),
      );

  tearDown(() {
    SignedLicense.resetForTest();
    Get.reset();
  });

  testWidgets('no signed license, active and grace allow writes, no notice',
      (tester) async {
    await pumpWidgetInApp(tester, const SizedBox());
    expect(licenseAllowsWrite(), isTrue);
    SignedLicense.current.value = check(LicenseState.active);
    expect(licenseAllowsWrite(), isTrue);
    SignedLicense.current.value = check(LicenseState.grace);
    expect(licenseAllowsWrite(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('License expired'), findsNothing);
  });

  testWidgets('read-only refuses and asks to pay and renew', (tester) async {
    await pumpWidgetInApp(tester, const SizedBox());
    SignedLicense.current.value = check(LicenseState.readOnly);
    expect(licenseAllowsWrite(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('License expired'), findsOneWidget);
    expect(find.textContaining('14 Nov 2026'), findsOneWidget);
    expect(find.textContaining('renew'), findsWidgets);

    await tester.tap(find.text('Enter renewal code'));
    await tester.pumpAndSettle();
    expect(find.byType(LicenseCodeDialog), findsOneWidget);
  });

  testWidgets('a suspended license says so instead of an expiry date',
      (tester) async {
    await pumpWidgetInApp(tester, const SizedBox());
    SignedLicense.current.value = check(LicenseState.readOnly, suspended: true);
    expect(licenseAllowsWrite(), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('License suspended'), findsOneWidget);
    expect(find.textContaining('suspended by your provider'), findsOneWidget);
    expect(find.textContaining('expired'), findsNothing);
    expect(
        LicenseReadOnlyException(check(LicenseState.readOnly, suspended: true)).toString(),
        contains('suspended by your provider'));
  });

  testWidgets('dashboard Add Bike and New Sale stop before the form',
      (tester) async {
    await pumpWidgetInApp(tester, const QuickActionsRow());
    SignedLicense.current.value = check(LicenseState.readOnly);

    await tester.tap(find.text('Add Bike'));
    await tester.pumpAndSettle();
    expect(find.byType(AddBikeDialog), findsNothing);
    expect(find.text('License expired'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('New Sale'));
    await tester.pumpAndSettle();
    expect(find.text('License expired'), findsOneWidget);
    expect(Get.currentRoute, isNot('/sales/new'));
  });

  test('every add, edit and delete button checks the license first', () {
    // File → how many entry points in it must call licenseAllowsWrite().
    const entries = {
      'lib/app/features/dashboard/presentation/widgets/quick_actions.dart': 2,
      'lib/app/features/sales/presentation/views/sales_view.dart': 1,
      'lib/app/features/sales/presentation/widgets/sale_card.dart': 1,
      'lib/app/features/inventory/presentation/views/inventory_view.dart': 3,
      'lib/app/features/investment/presentation/views/investment_view.dart': 2,
      'lib/app/features/reports/presentation/widgets/expense_tracker.dart': 3,
      'lib/app/features/customers/presentation/controllers/customers_controller.dart': 3,
      'lib/app/features/installments/presentation/views/installments_view.dart': 3,
      'lib/app/features/procurement/presentation/views/supplier_history_view.dart': 5,
      'lib/app/features/settings/presentation/widgets/database_settings_view.dart': 1, // factory reset
      'lib/app/features/reports/presentation/widgets/tax_report_view.dart': 2, // record or edit, delete a remittance
    };
    for (final e in entries.entries) {
      final calls =
          'licenseAllowsWrite()'.allMatches(File(e.key).readAsStringSync()).length;
      expect(calls, greaterThanOrEqualTo(e.value), reason: e.key);
    }
  });
}
// Authored by: Moazzam Samoo
