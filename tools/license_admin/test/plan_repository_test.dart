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

  PlanInput plan(String name,
          {int monthly = 3000, int six = 0, int yearly = 0, int phones = 1, int branches = 1, int staff = 2, bool priority = false}) =>
      PlanInput(
        name: name,
        prices: {BillingPeriod.monthly: monthly, BillingPeriod.sixMonths: six, BillingPeriod.yearly: yearly},
        phones: phones,
        branches: branches,
        staff: staff,
        prioritySupport: priority,
      );

  group('plans (categories: Basic, Pro, Max; each sold Monthly, 6 Months, Yearly)', () {
    test('a new category is stored in plans/ with its three prices and features, after the others', () async {
      final a = await repo.add(plan('Basic'));
      final b = await repo.add(plan('Pro', monthly: 3000, six: 15000, yearly: 28000, phones: 3, branches: 2, staff: 5));

      expect(store.docs['plans/${b.id}'], {
        'name': 'Pro',
        'prices': {'monthly': 3000, 'sixMonths': 15000, 'yearly': 28000},
        'phones': 3,
        'branches': 2,
        'staff': 5,
        'support': 'normal',
        'active': true,
        'order': a.order + 1,
        'updatedAt': now,
      });
      expect((await repo.list()).map((p) => p.name), ['Basic', 'Pro']);
      final pro = (await repo.list()).last;
      expect((pro.priceFor(BillingPeriod.sixMonths), pro.priceFor(BillingPeriod.yearly)), (15000, 28000));
      expect(pro.periods, BillingPeriod.values);
    });

    test('a period with no price is not sold', () async {
      final a = await repo.add(plan('Basic', monthly: 1500, yearly: 14000));
      expect(a.periods, [BillingPeriod.monthly, BillingPeriod.yearly]);
      expect(a.priceFor(BillingPeriod.sixMonths), 0);
    });

    test('priority support is stored as support: priority', () async {
      final m = await repo.add(plan('Max', priority: true));
      expect(store.docs['plans/${m.id}']!['support'], 'priority');
      expect((await repo.list()).single.prioritySupport, isTrue);
    });

    test('names, prices, phones, branches and staff are checked', () async {
      Future<void> bad(PlanInput p, String message) => expectLater(
          repo.add(p), throwsA(isA<ArgumentError>().having((e) => e.message, 'message', contains(message))));
      await bad(plan('  '), 'name');
      await bad(plan('X', monthly: 0), 'price');
      await bad(plan('X', monthly: -1), 'price');
      await bad(plan('X', phones: 0), 'phones');
      await bad(plan('X', phones: 51), 'phones');
      await bad(plan('X', branches: 0), 'branches');
      await bad(plan('X', branches: 4), 'branches');
      await bad(plan('X', staff: -1), 'staff');
      await bad(plan('X', staff: 51), 'staff');
      expect(store.docs, isEmpty);
    });

    test('two plans cannot have the same name (case and spaces ignored)', () async {
      await repo.add(plan('Monthly'));
      await expectLater(repo.add(plan(' monthly ')), throwsA(isA<ArgumentError>()));
    });

    test('edit changes name, prices and features; keeps order and active', () async {
      final a = await repo.add(plan('Basic'));
      await repo.setActive(a.id, false);
      final e = await repo.update(a.id, plan('Basic+', monthly: 3500, yearly: 30000, phones: 2, branches: 2, staff: 4));

      expect((e.name, e.priceFor(BillingPeriod.monthly), e.priceFor(BillingPeriod.yearly), e.phones, e.branches, e.staff),
          ('Basic+', 3500, 30000, 2, 2, 4));
      expect((e.active, e.order), (false, a.order));
      expect((await repo.list()).single.priceFor(BillingPeriod.monthly), 3500);
    });

    test('an edit keeps the old terms, so a payment sent before it gets what it paid for', () async {
      final a = await repo.add(plan('Pro', monthly: 3000, yearly: 28000, phones: 3));
      final paidAt = now.subtract(const Duration(minutes: 1));
      final later = PlanRepository(store, clock: () => now.add(const Duration(hours: 1)));
      await later.update(a.id, plan('Pro', monthly: 3500, yearly: 30000, phones: 2));
      final p = (await repo.list()).single;
      expect((p.termsAt(paidAt).priceFor(BillingPeriod.yearly), p.termsAt(paidAt).phones), (28000, 3));
      expect((p.termsAt(null).priceFor(BillingPeriod.yearly), p.termsAt(null).phones), (30000, 2));
    });

    test('edit may keep its own name, but not take another plan\'s', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.add(plan('Yearly'));
      await repo.update(a.id, plan('Monthly', monthly: 4000));
      await expectLater(repo.update(a.id, plan('YEARLY')), throwsA(isA<ArgumentError>()));
    });

    test('hide and show: nothing is deleted; the app reads only active plans', () async {
      final a = await repo.add(plan('Monthly'));
      await repo.add(plan('Yearly'));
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
      await repo.update(a.id, plan('Monthly', monthly: 3500));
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
        'jazzCashTitle': '',
        'easyPaisa': '',
        'easyPaisaTitle': '',
        'bankName': '',
        'accountTitle': '',
        'accountNumber': '',
        'iban': '',
        'lifetimePricePkr': 0,
        'extensions': {'monthly': 0, 'sixMonths': 0, 'yearly': 0},
        'whatsapp': '0323-2224008',
        'autoApproveTrials': false,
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

    test('JazzCash and EasyPaisa have an account title; a bank can have an IBAN instead of a number', () async {
      await repo.saveConfig(const BillingConfig(
        jazzCash: '0300-1234567',
        jazzCashTitle: ' Moazzam Samoo ',
        easyPaisa: '0345-7654321',
        easyPaisaTitle: 'M. Samoo',
        bankName: 'Meezan Bank',
        iban: ' PK36MEZN0001010123456789 ',
      ));
      final c = await repo.config();
      expect((c.jazzCashTitle, c.easyPaisaTitle, c.iban, c.accountNumber),
          ('Moazzam Samoo', 'M. Samoo', 'PK36MEZN0001010123456789', ''));
      expect(const BillingConfig(bankName: 'Meezan Bank', iban: 'PK36').hasPaymentAccount, isTrue);
    });

    test('limits are checked', () async {
      for (final bad in [
        const BillingConfig(trialDays: 0),
        const BillingConfig(trialDays: 91),
        const BillingConfig(deleteAfterDays: 0),
        const BillingConfig(deleteAfterDays: 61),
        const BillingConfig(lifetimeDiscountPercent: -1),
        const BillingConfig(lifetimeDiscountPercent: 101),
        const BillingConfig(lifetimePricePkr: -1),
        const BillingConfig(extensionMonthly: -5),
        const BillingConfig(whatsapp: '12345'),
      ]) {
        await expectLater(repo.saveConfig(bad), throwsA(isA<ArgumentError>()));
      }
      expect(store.docs, isEmpty);
    });
  });

  group('Windows license sales (website and License Manager, plan §9)', () {
    test('defaults: Lifetime not priced yet, owner WhatsApp, trials approved by hand', () async {
      final c = await repo.config();
      expect((c.lifetimePricePkr, c.extensionMonthly, c.extensionSixMonths, c.extensionYearly), (0, 0, 0, 0));
      expect((c.whatsapp, c.autoApproveTrials), ('0323-2224008', false));
    });

    test('Lifetime price, extension prices and WhatsApp are saved; the number is written 03XX-XXXXXXX', () async {
      await repo.saveConfig(const BillingConfig(
        lifetimePricePkr: 15000,
        extensionMonthly: 1500,
        extensionYearly: 9000,
        whatsapp: '+92 300 1234567',
      ));
      expect(store.docs['billing/config']!['extensions'], {'monthly': 1500, 'sixMonths': 0, 'yearly': 9000});
      final c = await repo.config();
      expect((c.lifetimePricePkr, c.extensionMonthly, c.extensionSixMonths, c.extensionYearly), (15000, 1500, 0, 9000));
      expect(c.whatsapp, '0300-1234567');
    });

    test('a price change keeps the old prices in history with the day they stopped', () async {
      await repo.saveConfig(const BillingConfig(lifetimePricePkr: 15000, extensionYearly: 9000));
      await repo.saveConfig(const BillingConfig(lifetimePricePkr: 15000, extensionYearly: 9000, trialDays: 20));
      expect(store.docs['billing/config']!['history'], isNull, reason: 'same prices: no history line');

      await repo.saveConfig(const BillingConfig(lifetimePricePkr: 18000, extensionYearly: 9000));
      await repo.saveConfig(const BillingConfig(lifetimePricePkr: 20000, extensionYearly: 10000));
      final history = store.docs['billing/config']!['history'] as List;
      expect(history, [
        {'lifetimePricePkr': 15000, 'extensions': {'monthly': 0, 'sixMonths': 0, 'yearly': 9000}, 'until': now},
        {'lifetimePricePkr': 18000, 'extensions': {'monthly': 0, 'sixMonths': 0, 'yearly': 9000}, 'until': now},
      ]);
      expect((await repo.config()).lifetimePricePkr, 20000);
    });

    test('the price change is written to billing_log', () async {
      await repo.saveConfig(const BillingConfig(lifetimePricePkr: 15000));
      final line = (await store.list('billing_log')).last.data['detail'] as String;
      expect(line, contains('Lifetime Rs 15000'));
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
