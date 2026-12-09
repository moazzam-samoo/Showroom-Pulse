import 'package:showroom_domain/showroom_domain.dart';
import 'package:test/test.dart';

/// The PC's figures the phone must show the same way: capital pools
/// (InvestmentService.getCategoryFinancials), sale profit
/// (ReportsRepository._saleProfit) and the last installment.
void main() {
  const personal = InvestmentCategoryEnum.personalCapital;
  const partnership = InvestmentCategoryEnum.partnership;

  group('CapitalLedger.pools', () {
    test('available = injected − withdrawn − funded bikes + returns, per pool', () {
      final pools = CapitalLedger.pools(
        entries: const [
          LedgerEntry(kind: LedgerKind.capitalInjection, category: personal, amountPaisa: 100000),
          LedgerEntry(kind: LedgerKind.capitalInjection, category: partnership, amountPaisa: 500000),
          // An expense taken from two pools.
          LedgerEntry(
              kind: LedgerKind.withdrawal,
              category: InvestmentCategoryEnum.expense,
              amountPaisa: 90000,
              returnPersonalPaisa: 80000,
              returnPartnershipPaisa: 10000),
          // Revenue back to the pools in proportion to the bike's funding.
          LedgerEntry(
              kind: LedgerKind.bikeSale,
              category: InvestmentCategoryEnum.other,
              amountPaisa: 300000,
              returnPartnershipPaisa: 300000),
          // The bike purchase row itself is not counted: the bike's fundedBy is.
          LedgerEntry(kind: LedgerKind.bikePurchase, category: InvestmentCategoryEnum.other, amountPaisa: 250000),
        ],
        bikeFunding: const [
          {partnership: 250000},
        ],
      );

      expect(pools[personal]!.withdrawnPaisa, 80000);
      expect(pools[personal]!.availablePaisa, 20000);
      expect(pools[partnership]!.injectedPaisa, 500000);
      expect(pools[partnership]!.withdrawnPaisa, 10000);
      expect(pools[partnership]!.allocatedPaisa, 250000);
      expect(pools[partnership]!.returnedPaisa, 300000);
      expect(pools[partnership]!.availablePaisa, 540000);
      expect(pools.keys, CapitalPools.order);
    });

    test('an old withdrawal without a pool split comes out of its own category', () {
      final pools = CapitalLedger.pools(entries: const [
        LedgerEntry(kind: LedgerKind.capitalInjection, category: partnership, amountPaisa: 50000),
        LedgerEntry(kind: LedgerKind.withdrawal, category: partnership, amountPaisa: 20000),
        LedgerEntry(kind: LedgerKind.withdrawal, category: InvestmentCategoryEnum.expense, amountPaisa: 7000),
      ], bikeFunding: const []);
      expect(pools[partnership]!.withdrawnPaisa, 20000);
      expect(pools[partnership]!.availablePaisa, 30000);
      expect(pools[personal]!.withdrawnPaisa, 0);
    });

    test('kind names are the PC enum names; unknown kinds are other', () {
      expect(LedgerKind.parse('installmentPayment'), LedgerKind.installmentPayment);
      expect(LedgerKind.parse('somethingNew'), LedgerKind.other);
    });
  });

  group('SaleProfit.profitPaisa', () {
    test('cash: received minus purchase; nothing received uses the sale total', () {
      expect(
          SaleProfit.profitPaisa(
              cash: true, receivedPaisa: 290000, totalPaisa: 300000, purchasePaisa: 250000),
          40000);
      expect(
          SaleProfit.profitPaisa(cash: true, receivedPaisa: 0, totalPaisa: 300000, purchasePaisa: 250000),
          50000);
    });

    test('installment: only once completed, total paid minus purchase', () {
      expect(
          SaleProfit.profitPaisa(
              cash: false,
              receivedPaisa: 50000,
              totalPaisa: 180000,
              purchasePaisa: 150000,
              contractCompleted: false,
              contractPaidPaisa: 120000),
          isNull);
      expect(
          SaleProfit.profitPaisa(
              cash: false,
              receivedPaisa: 35000,
              totalPaisa: 125000,
              purchasePaisa: 100000,
              contractCompleted: true,
              contractPaidPaisa: 60000),
          -40000);
    });
  });

  test('last installment: the loan less the other months; one month is the loan', () {
    expect(InstallmentCalculator.lastInstallmentFor(loan: 150000, monthlyEMI: 25100, months: 6), 24500);
    expect(InstallmentCalculator.lastInstallmentFor(loan: 150000, monthlyEMI: 150000, months: 1), 150000);
    expect(InstallmentCalculator.lastInstallmentFor(loan: 0, monthlyEMI: 0, months: 6), 0);
    final calc = InstallmentCalculator.calculate(
        originalPrice: 180000,
        cashPrice: 180000,
        markupType: MarkupType.fixed,
        markupValue: 20000,
        downPayment: 50000,
        months: 6);
    expect(calc.lastInstallment,
        InstallmentCalculator.lastInstallmentFor(loan: 150000, monthlyEMI: calc.monthlyEMI, months: 6));
  });
}
// Authored by: Moazzam Samoo
