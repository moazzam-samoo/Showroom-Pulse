import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:tahir_showroom/app/data/models/installment_contract.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/widgets/kpi_section.dart';
import 'package:tahir_showroom/app/features/dashboard/presentation/widgets/upcoming_installments.dart';
import 'package:tahir_showroom/app/features/installments/presentation/widgets/payment_summary_cards.dart';
import 'package:tahir_showroom/app/features/installments/presentation/widgets/payment_timeline.dart';
import 'package:tahir_showroom/app/features/installments/presentation/widgets/progress_ring.dart';
import 'package:tahir_showroom/app/features/investment/presentation/widgets/investment_summary_card.dart';
import 'package:tahir_showroom/app/features/reports/presentation/widgets/kpi_summary_cards.dart';
import 'package:tahir_showroom/app/features/reports/presentation/widgets/profit_summary_table.dart';

import '../helpers/pump.dart';

void main() {
  group('installments', () {
    testWidgets('ProgressRing shows paid / total months', (tester) async {
      await pumpWidgetInApp(tester, const ProgressRing(paymentsMade: 4, totalMonths: 12));
      expect(find.text('4/12'), findsOneWidget);
    });

    testWidgets('ProgressRing copes with 0 months', (tester) async {
      await pumpWidgetInApp(tester, const ProgressRing(paymentsMade: 0, totalMonths: 0));
      expect(tester.takeException(), isNull);
    });

    testWidgets('ContractStatusBadge renders every status', (tester) async {
      await pumpWidgetInApp(tester, Wrap(children: [
        for (final s in ContractStatusEnum.values) ContractStatusBadge(status: s),
      ]));
      expect(find.byType(ContractStatusBadge), findsNWidgets(ContractStatusEnum.values.length));
    });

    testWidgets('PaymentSummaryCards shows amounts and an overdue next due date', (tester) async {
      await pumpWidgetInApp(
        tester,
        PaymentSummaryCards(
          totalAmount: 130000,
          paidAmount: 50000,
          remainingAmount: 80000,
          downPayment: 10000,
          monthlyEMI: 10000,
          nextDueDate: DateTime.now().subtract(const Duration(days: 5)),
        ),
      );
      expect(find.text('Total Amount'), findsOneWidget);
      expect(find.text('Remaining'), findsOneWidget);
      expect(find.textContaining('80,000'), findsWidgets);
      expect(find.textContaining('days overdue'), findsOneWidget);
    });

    testWidgets('PaymentSummaryCards marks a completed contract', (tester) async {
      await pumpWidgetInApp(
        tester,
        const PaymentSummaryCards(
          totalAmount: 130000,
          paidAmount: 130000,
          remainingAmount: 0,
          downPayment: 10000,
          monthlyEMI: 10000,
          isCompleted: true,
        ),
      );
      expect(find.text('Completed'), findsWidgets);
    });

    testWidgets('PaymentTimeline lists payments and records new ones', (tester) async {
      var recorded = false;
      await pumpWidgetInApp(
        tester,
        SizedBox(
          height: 600,
          child: PaymentTimeline(
            payments: [
              Payment()
                ..contractId = 1
                ..amount = 10000
                ..isDownPayment = true
                ..paymentDate = DateTime(2026, 1, 10),
              Payment()
                ..contractId = 1
                ..amount = 12500
                ..paymentDate = DateTime(2026, 2, 10),
            ],
            onRecordPayment: () => recorded = true,
          ),
        ),
      );
      expect(find.textContaining('12,500'), findsWidgets);
      final button = find.textContaining('Record');
      if (button.evaluate().isNotEmpty) {
        await tester.tap(button.first);
        expect(recorded, isTrue);
      }
    });
  });

  group('dashboard', () {
    testWidgets('KpiCard shows title, value and alert', (tester) async {
      var tapped = false;
      await pumpWidgetInApp(
        tester,
        SizedBox(
          width: 300,
          child: KpiCard(
            title: 'Pending Installments',
            value: 'Rs 1,20,000',
            icon: LucideIcons.wallet,
            showAlert: true,
            alertText: '3 overdue',
            onTap: () => tapped = true,
          ),
        ),
      );
      expect(find.text('Pending Installments'), findsOneWidget);
      expect(find.text('Rs 1,20,000'), findsOneWidget);
      await tester.tap(find.text('Pending Installments'));
      expect(tapped, isTrue);
    });

    testWidgets('UpcomingInstallmentsWidget lists customers and handles an empty list', (tester) async {
      await pumpWidgetInApp(
        tester,
        SizedBox(
          height: 500,
          child: UpcomingInstallmentsWidget(installments: [
            UpcomingInstallment(
              customerName: 'Late Customer',
              bikeModel: 'Honda',
              amount: 10000,
              dueDate: DateTime.now().subtract(const Duration(days: 2)),
              isOverdue: true,
            ),
            UpcomingInstallment(
              customerName: 'Soon Customer',
              bikeModel: 'Suzuki',
              amount: 9000,
              dueDate: DateTime.now().add(const Duration(days: 3)),
            ),
          ]),
        ),
      );
      expect(find.text('Late Customer'), findsOneWidget);
      expect(find.text('Soon Customer'), findsOneWidget);

      await pumpWidgetInApp(tester, const SizedBox(height: 400, child: UpcomingInstallmentsWidget()));
      expect(tester.takeException(), isNull);
    });
  });

  group('reports', () {
    testWidgets('KpiSummaryCards shows the three totals', (tester) async {
      await pumpWidgetInApp(
        tester,
        const KpiSummaryCards(totalRevenue: 500000, totalExpenses: 20000, netProfit: 30000),
      );
      expect(find.text('Available Cash'), findsOneWidget);
      expect(find.text('Total Expenses'), findsOneWidget);
      expect(find.text('Net Profit'), findsOneWidget);
      expect(find.textContaining('500,000'), findsOneWidget);
    });

    testWidgets('ProfitSummaryTable shows one row per model', (tester) async {
      await pumpWidgetInApp(
        tester,
        const ProfitSummaryTable(data: {
          'HONDA CG125 MODEL 2025': {'cash': 50000, 'installment': 40000, 'total': 90000, 'earned': 90000, 'assetValue': 190000},
          'SUZUKI GS150 MODEL 2025': {'cash': 30000, 'installment': 0, 'total': 30000, 'earned': 30000, 'assetValue': 150000},
        }),
      );
      expect(find.textContaining('HONDA CG125'), findsOneWidget);
      expect(find.textContaining('SUZUKI GS150'), findsOneWidget);
    });

    testWidgets('ProfitSummaryTable handles no data', (tester) async {
      await pumpWidgetInApp(tester, const ProfitSummaryTable(data: {}));
      expect(tester.takeException(), isNull);
    });
  });

  group('investment', () {
    testWidgets('InvestmentSummaryCard shows title and amount', (tester) async {
      await pumpWidgetInApp(
        tester,
        const SizedBox(
          width: 320,
          child: InvestmentSummaryCard(
            title: 'Available Balance',
            amount: 'Rs 7,50,000',
            icon: LucideIcons.wallet,
            color: Colors.green,
            subtitle: 'after purchases',
          ),
        ),
      );
      expect(find.text('Available Balance'), findsOneWidget);
      expect(find.text('Rs 7,50,000'), findsOneWidget);
    });
  });
}
