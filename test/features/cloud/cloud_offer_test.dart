import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_offer.dart';

/// Screen 1 (Upgrade to Cloud): the plans, trial length and Lifetime
/// discount as the License Manager's Plans tab stores them (plan §4.6).
void main() {
  Map<String, Object?> plan(String name, int days, int price, {bool active = true, int order = 0, int phones = 1}) =>
      {'name': name, 'days': days, 'pricePkr': price, 'phones': phones, 'active': active, 'order': order};

  test('only active plans, in the developer\'s order', () {
    final o = CloudOffer.from({
      'p3': plan('Yearly', 365, 30000, order: 2),
      'p1': plan('Monthly', 30, 3000, order: 0),
      'p2': plan('Old', 90, 8000, active: false, order: 1),
      'p4': plan('6 Months', 180, 16000, order: 1),
    }, {'trialDays': 10, 'lifetimeDiscountPercent': 25});
    expect(o.plans.map((p) => p.name), ['Monthly', '6 Months', 'Yearly']);
    expect((o.trialDays, o.lifetimeDiscountPercent), (10, 25));
  });

  test('without billing/config the defaults apply (15 days, 20%)', () {
    final o = CloudOffer.from({'p1': plan('Monthly', 30, 3000)}, null);
    expect((o.trialDays, o.lifetimeDiscountPercent), (15, 20));
  });

  test('a Lifetime customer pays the discounted price, rounded to the rupee', () {
    final o = CloudOffer.from({'p1': plan('Monthly', 30, 2999)}, {'lifetimeDiscountPercent': 20});
    final p = o.plans.single;
    expect(o.priceFor(p, lifetime: false), 2999);
    expect(o.priceFor(p, lifetime: true), 2399);
  });

  test('a broken plan document is skipped, not shown with zeros', () {
    final o = CloudOffer.from({
      'p1': plan('Monthly', 30, 3000),
      'bad': {'name': 'No price', 'days': 30, 'active': true},
      'bad2': {'name': '', 'days': 30, 'pricePkr': 100, 'active': true},
    }, null);
    expect(o.plans.map((p) => p.name), ['Monthly']);
  });

  test('a plan length in words', () {
    expect(CloudOffer.lengthLabel(30), '1 month');
    expect(CloudOffer.lengthLabel(180), '6 months');
    expect(CloudOffer.lengthLabel(365), '1 year');
    expect(CloudOffer.lengthLabel(730), '2 years');
    expect(CloudOffer.lengthLabel(45), '45 days');
    expect(CloudOffer.lengthLabel(1), '1 day');
  });
}
// Authored by: Moazzam Samoo
