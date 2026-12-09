import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/data/models/payment.dart';
import 'package:tahir_showroom/app/data/models/sale.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_guard.dart';
import 'package:tahir_showroom/app/features/sales/domain/sale_reversal.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  group('claimBikeForSaleInTxn (review #6)', () {
    test('returns the bike as it is in the DB now, not the stale screen copy', () async {
      final bike = await env.addBike(engine: 'E1', chassis: 'C1');
      final fresh = (await env.isar.bikes.get(bike.id))!..cashSalePrice = 199000;
      await env.isar.writeTxn(() => env.isar.bikes.put(fresh));

      final claimed = await env.isar.writeTxn(() => claimBikeForSaleInTxn(env.isar, bike.id));

      expect(claimed.cashSalePrice, 199000);
    });

    test('a bike sold meanwhile (other screen) cannot be sold again', () async {
      final bike = await env.addBike(engine: 'E1', chassis: 'C1');
      final sold = (await env.isar.bikes.get(bike.id))!..status = BikeStatusEnum.sold;
      await env.isar.writeTxn(() => env.isar.bikes.put(sold));

      await expectLater(
        env.isar.writeTxn(() => claimBikeForSaleInTxn(env.isar, bike.id)),
        throwsA(isA<BikeNotAvailableException>()),
      );
    });

    test('a bike deleted meanwhile cannot be sold', () async {
      await expectLater(
        env.isar.writeTxn(() => claimBikeForSaleInTxn(env.isar, 999)),
        throwsA(isA<BikeNotAvailableException>()),
      );
    });

    test('two sales of the same bike at the same moment: only one wins', () async {
      final bike = await env.addBike(engine: 'E1', chassis: 'C1');

      Future<String> sell() => env.isar
          .writeTxn(() async {
            final b = await claimBikeForSaleInTxn(env.isar, bike.id);
            b.status = BikeStatusEnum.sold;
            await env.isar.bikes.put(b);
          })
          .then((_) => 'ok')
          .catchError((Object e) => e is BikeNotAvailableException ? 'refused' : 'other: $e');

      final results = await Future.wait([sell(), sell()]);
      expect(results..sort(), ['ok', 'refused']);
    });
  });

  group('cash-sale reversal (review #7)', () {
    test('removes the legacy "Full Cash Payment" row of that sale only', () async {
      final bike = await env.addBike(engine: 'E1', chassis: 'C1');
      final customer = await env.addCustomer();
      final saleDate = DateTime(2026, 2, 10, 14, 30);
      final sale = Sale()
        ..saleType = SaleType.cash
        ..saleDate = saleDate
        ..bikeId = bike.id
        ..customerId = customer.id
        ..totalAmount = 150000
        ..receivedAmount = 150000;
      await env.isar.writeTxn(() async {
        await env.isar.sales.put(sale);
        // the row old versions wrote for this sale
        await env.isar.payments.put(Payment()
          ..contractId = 0
          ..amount = 150000
          ..paymentDate = saleDate.add(const Duration(milliseconds: 5))
          ..notes = 'Full Cash Payment');
        // another cash sale's row (different day) must stay
        await env.isar.payments.put(Payment()
          ..contractId = 0
          ..amount = 150000
          ..paymentDate = DateTime(2026, 3, 1)
          ..notes = 'Full Cash Payment');
      });

      await env.isar.writeTxn(() => reverseSaleInTxn(env.isar, sale));

      final left = await env.isar.payments.where().findAll();
      expect(left.single.paymentDate, DateTime(2026, 3, 1));
    });
  });
}

// Authored by: Moazzam Samoo
