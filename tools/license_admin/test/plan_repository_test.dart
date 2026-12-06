import 'package:license_admin/firestore_rest.dart';
import 'package:license_admin/plan_repository.dart';
import 'package:test/test.dart';

/// Cloud plans and trial settings, edited by the owner in the License
/// Manager and read by the Windows app's Go Online wizard (plan §4.6).
void main() {
  late MemoryDocStore store;
  late PlanRepository repo;
  final now = DateTime.utc(2026, 12, 5, 10);

  setUp(() {
    store = MemoryDocStore();
    repo = PlanRepository(store, clock: () => now);
  });

  PlanInput plan(String name, {int days = 30, int price = 3000, int phones = 1}) =>
      PlanInput(name: name, days: days, pricePkr: price, phones: phones);

  group('plans', () {
    test('a new plan is stored in plans/, active, after the others', () async {
      final a = await repo.add(plan('Monthly'));
      final b = await repo.add(plan('Yearly', days: 365, price: 30000, phones: 3));

      expect(store.docs['plans/${b.id}'], {
        'name': 'Yearly',
        'days': 365,
        'pricePkr': 30000,
        'phones': 3,
        'active': true,
        'order': a.order + 1,
        'updatedAt': now,
      });
      expect((await repo.list()).map((p) => p.name), ['Monthly', 'Yearly']);
    });

    test('names, days, price and phones are checked', () async {
      Future<void> bad(PlanInput p, String message) => expectLater(
          repo.add(p), throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains(message))));
      await bad(plan('  '), 'name');
      await bad(plan('X', days: 0), 'days');
      await bad(plan('X', days: 3651), 'days');
      await bad(plan('X', price: 0), 'price');
      await bad(plan('X', phones: 0), 'phones');
      await bad(plan('X', phones: 51), 'phones');
      expect(store.docs, isEmpty);
    });

    test('two plans cannot have the same name (case and spaces ignored)', () async {
      await repo.add(plan('Monthly'));
      await expectLater(repo.add(plan(' monthly ')), throwsA(isA<ArgumentError>()));
    });

    test('edit changes name, days, price and phones; keeps order and active', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.setActive(a.id, false);
      final e = await repo.update(a.id, plan('Month', days: 31, price: 3500, phones: 2));

      expect((e.name, e.days, e.pricePkr, e.phones, e.active, e.order), ('Month', 31, 3500, 2, false, a.order));
      expect((await repo.list()).single.pricePkr, 3500);
    });

    test('edit may keep its own name, but not take another plan\'s', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.add(plan('Yearly', days: 365));
      await repo.update(a.id, plan('Monthly', price: 4000));
      await expectLater(repo.update(a.id, plan('YEARLY')), throwsA(isA<ArgumentError>()));
    });

    test('hide and show: nothing is deleted; the app reads only active plans', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.add(plan('Yearly', days: 365));
      await repo.setActive(a.id, false);

      expect((await repo.list()).length, 2);
      expect((await repo.list(activeOnly: true)).map((p) => p.name), ['Yearly']);
      await repo.setActive(a.id, true);
      expect((await repo.list(activeOnly: true)).length, 2);
    });

    test('move up and down swaps with the neighbour; the ends stay put', () async {
      await repo.add(plan('A'));
      final b = await repo.add(plan('B'));
      await repo.add(plan('C'));

      await repo.move(b.id, -1);
      expect((await repo.list()).map((p) => p.name), ['B', 'A', 'C']);
      await repo.move(b.id, -1);
      expect((await repo.list()).map((p) => p.name), ['B', 'A', 'C']);
      await repo.move(b.id, 1);
      await repo.move(b.id, 1);
      expect((await repo.list()).map((p) => p.name), ['A', 'C', 'B']);
    });

    test('a missing plan is an error', () async {
      await expectLater(repo.update('nope', plan('X')), throwsA(isA<ArgumentError>()));
      await expectLater(repo.setActive('nope', false), throwsA(isA<ArgumentError>()));
    });

    test('every change is written to billing_log', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.update(a.id, plan('Monthly', price: 3500));
      await repo.setActive(a.id, false);
      final log = (await store.list('billing_log')).map((d) => d.data['action']).toList();
      expect(log, unorderedEquals(['plan added', 'plan edited', 'plan hidden']));
      final edited = (await store.list('billing_log')).singleWhere((d) => d.data['action'] == 'plan edited');
      expect(edited.data['detail'], contains('3500'));
    });
  });

  group('billing config', () {
    test('defaults when nothing is stored: 15 trial days, delete after 5, 20% Lifetime discount', () async {
      final c = await repo.config();
      expect((c.trialDays, c.deleteAfterDays, c.lifetimeDiscountPercent, c.currency), (15, 5, 20, 'PKR'));
    });

    test('saved to billing/config and read back', () async {
      await repo.saveConfig(const BillingConfig(trialDays: 30, deleteAfterDays: 7, lifetimeDiscountPercent: 25));
      expect(store.docs['billing/config'], {
        'trialDays': 30,
        'deleteAfterDays': 7,
        'lifetimeDiscountPercent': 25,
        'currency': 'PKR',
        'jazzCash': '',
        'easyPaisa': '',
        'bankName': '',
        'accountTitle': '',
        'accountNumber': '',
        'updatedAt': now,
      });
      final c = await repo.config();
      expect((c.trialDays, c.deleteAfterDays, c.lifetimeDiscountPercent), (30, 7, 25));
    });

    test('where owners pay (shown in the app Pay / Renew), trimmed', () async {
      await repo.saveConfig(const BillingConfig(
        jazzCash: ' 0300-1234567 ',
        easyPaisa: '0345-7654321',
        bankName: 'Meezan Bank',
        accountTitle: 'Moazzam Samoo',
        accountNumber: 'PK00MEZN0000000000000000',
      ));
      final c = await repo.config();
      expect((c.jazzCash, c.easyPaisa, c.bankName, c.accountTitle, c.accountNumber),
          ('0300-1234567', '0345-7654321', 'Meezan Bank', 'Moazzam Samoo', 'PK00MEZN0000000000000000'));
      expect(c.hasPaymentAccount, isTrue);
      expect(const BillingConfig().hasPaymentAccount, isFalse);
    });

    test('limits are checked', () async {
      for (final bad in [
        const BillingConfig(trialDays: 0),
        const BillingConfig(trialDays: 91),
        const BillingConfig(deleteAfterDays: 0),
        const BillingConfig(deleteAfterDays: 61),
        const BillingConfig(lifetimeDiscountPercent: -1),
        const BillingConfig(lifetimeDiscountPercent: 101),
      ]) {
        await expectLater(repo.saveConfig(bad), throwsA(isA<ArgumentError>()));
      }
      expect(store.docs, isEmpty);
    });
  });

  group('price for a Lifetime customer', () {
    test('the discount is taken off and rounded to the nearest rupee', () {
      const c = BillingConfig(lifetimeDiscountPercent: 20);
      expect(c.priceFor(3000, lifetime: true), 2400);
      expect(c.priceFor(3000, lifetime: false), 3000);
      expect(const BillingConfig(lifetimeDiscountPercent: 15).priceFor(2999, lifetime: true), 2549);
    });
  });
}
// Authored by: Moazzam Samoo
