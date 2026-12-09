import 'package:showroom_domain/showroom_domain.dart';
import 'package:test/test.dart';

void main() {
  test('spends personal, partnership, other, loan in that order', () {
    final split = CapitalPools.split(250, {
      InvestmentCategoryEnum.personalCapital: 100,
      InvestmentCategoryEnum.partnership: 100,
      InvestmentCategoryEnum.other: 100,
      InvestmentCategoryEnum.loan: 100,
    });
    expect((split.personal, split.partnership, split.other, split.loan),
        (100, 100, 50, 0));
  });

  test('skips empty and negative pools', () {
    final split = CapitalPools.split(60, {
      InvestmentCategoryEnum.personalCapital: -500,
      InvestmentCategoryEnum.partnership: 0,
      InvestmentCategoryEnum.other: 100,
    });
    expect((split.personal, split.partnership, split.other, split.loan),
        (0, 0, 60, 0));
  });

  test('takes only what the pools hold when the amount is larger', () {
    final split = CapitalPools.split(500, {
      InvestmentCategoryEnum.personalCapital: 100,
      InvestmentCategoryEnum.loan: 50,
    });
    expect((split.personal, split.partnership, split.other, split.loan),
        (100, 0, 0, 50));
  });

  test('non-pool categories are ignored', () {
    final split = CapitalPools.split(100, {
      InvestmentCategoryEnum.expense: 1000,
      InvestmentCategoryEnum.maintenance: 1000,
      InvestmentCategoryEnum.personalUse: 1000,
    });
    expect((split.personal, split.partnership, split.other, split.loan),
        (0, 0, 0, 0));
  });
}
// Authored by: Moazzam Samoo
