import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_domain/showroom_domain.dart';
import 'package:showroom_pulse_mobile/data/fixtures/fixture_clock.dart';
import 'package:showroom_pulse_mobile/data/fixtures/sample_fixtures.dart';
import 'package:showroom_pulse_mobile/data/models/bike_record.dart';
import 'package:showroom_pulse_mobile/data/models/subscription_info.dart';

void main() {
  test('owner and demo workspaces preserve branch, masked IDs, and bike counts', () {
    final owner = SampleFixtures.buildOwnerWorkspace();
    final demo = SampleFixtures.buildDemoWorkspace();

    expect(owner.showroomName, 'Sample Motors');
    expect(owner.branchName, 'Saddar');
    expect(demo.showroomName, 'Showroom Pulse Demo');
    expect(demo.branchName, 'Saddar');

    for (final ds in [owner, demo]) {
      expect(ds.customers.length, 7);
      expect(
        ds.customers.any((c) => c.fullName == 'Ali Demo'),
        isTrue,
      );
      expect(
        ds.customers.any((c) => c.fullName == 'Sara Demo'),
        isTrue,
      );
      for (final c in ds.customers) {
        expect(RegExp(r'\d{11}').hasMatch(c.maskedPhone), isFalse);
        expect(RegExp(r'\d{13}').hasMatch(c.maskedCnic), isFalse);
      }

      expect(ds.bikes.length, 14);
      expect(
        ds.bikes.where((b) => b.status == BikeStatus.available).length,
        5,
      );
      expect(
        ds.bikes.where((b) => b.status == BikeStatus.installment).length,
        5,
      );
      expect(
        ds.bikes.where((b) => b.status == BikeStatus.sold).length,
        4,
      );
    }
  });

  test('contract #SP-409 and #SP-392 match showroom_domain math exactly', () {
    final ds = SampleFixtures.buildOwnerWorkspace();
    final now = FixtureClock.now;

    final ali = ds.contracts.firstWhere((c) => c.contractNumber == '#SP-409');
    expect(ali.grossPaisa, 12800000); // Rs 1,28,000
    expect(ali.upfrontPaisa, 3800000); // Rs 38,000
    expect(ali.remainingPaisa, 9000000); // Rs 90,000
    expect(ali.months, 6);
    expect(ali.monthlyEmiPaisa, 1500000); // Rs 15,000
    expect(ali.taxPaisa, 1800000); // Rs 18,000
    expect(ali.nextDueDate(now), DateTime(2026, 12, 10));
    expect(ali.derivedStatus(now), ContractStatusEnum.active);
    expect(ali.buildSchedule(now).length, 6);

    final sara = ds.contracts.firstWhere((c) => c.contractNumber == '#SP-392');
    expect(sara.remainingPaisa, 4500000); // Rs 45,000
    expect(sara.nextDueDate(now), DateTime(2026, 12, 8));
    expect(sara.derivedStatus(now), ContractStatusEnum.overdue);
  });

  test('cross-screen KPIs, capital pools, and tax liability reconcile to the paisa', () {
    final ds = SampleFixtures.buildOwnerWorkspace();

    // Available stock totals
    expect(ds.availableStockCostPaisa, 110000000); // Rs 11,00,000
    expect(ds.availableStockAskingPaisa, 123990000); // Rs 12,39,900

    // Installment filter counts & due totals
    expect(ds.dueTodayAndOverdueCount, 3);
    expect(ds.dueTodayAndOverduePaisa, 5000000); // Rs 50,000
    expect(ds.contractsDueToday.length, 1);
    expect(ds.contractsOverdue.length, 2);
    expect(ds.contractsDueThisWeek.length, 2);
    expect(ds.activeContracts.length, 5);
    expect(ds.totalVerifiedRemainingPaisa, 44000000); // Rs 4,40,000

    // Today & This Month sales and net profit
    expect(ds.todaySalesCount, 2);
    expect(ds.todaySalesPaisa, 31000000); // Rs 3,10,000
    expect(ds.thisMonthCashSalesPaisa, 47500000); // Rs 4,75,000
    expect(ds.thisMonthGrossProfitPaisa, 10000000); // Rs 1,00,000
    expect(ds.thisMonthExpensesPaisa, 4700000); // Rs 47,000
    expect(ds.thisMonthNetProfitPaisa, 5300000); // Rs 53,000

    // Capital pools & zero-drift available cash
    expect(ds.totalInvestedPaisa, 290000000); // Rs 29,00,000
    expect(ds.totalAllocatedCostPaisa, 232300000); // Rs 23,23,000
    expect(ds.totalReturnsPaisa, 105100000); // Rs 10,51,000
    expect(ds.allTimeExpensesPaisa, 5500000); // Rs 55,000
    expect(ds.availableCashPaisa, 157300000); // Rs 15,73,000
    final poolSum = ds.poolSummaries.fold<int>(
      0,
      (sum, p) => sum + p.availablePaisa,
    );
    expect(poolSum, ds.availableCashPaisa);

    // Tax liability (separate from capital & profit)
    expect(ds.activeTaxCollectedPaisa, 14940000); // Rs 1,49,400
    expect(ds.cancelledTaxPaisa, 1800000); // Rs 18,000
    expect(ds.totalRemittancesPaisa, 4000000); // Rs 40,000
    expect(ds.netTaxLiabilityPaisa, 10940000); // Rs 1,09,400
    expect(ds.thisMonthTaxCollectedPaisa, 5580000); // Rs 55,800
  });

  test('all 8 CloudPlanKind presets contain safe renewal text and zero prices', () {
    for (final kind in CloudPlanKind.values) {
      final info = SampleFixtures.subscriptionPreset(kind);
      expect(info.kind, kind);
      expect(info.renewalGuidance, 'Renew on your Windows PC: Settings → Cloud');
      final combined = '${info.title} ${info.statusBadge} ${info.untilText} '
          '${info.bannerText ?? ''} ${info.renewalGuidance}';
      expect(combined.contains('Rs '), isFalse);
      expect(combined.contains('PKR'), isFalse);
    }
  });
}
// Authored by: Moazzam Samoo
