import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';
import 'package:tahir_showroom/app/features/inventory/domain/bike_data_repair.dart';
import 'package:tahir_showroom/app/features/inventory/presentation/controllers/inventory_controller.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  group('BikeDataRepair.movePapersToDealerFields', () {
    test('moves papers of unsold stock from customer to dealer fields', () async {
      final bike = await env.addBike();
      bike
        ..isCustomerPapersDelivered = false
        ..customerPapersPromisedDate = DateTime(2026, 5, 5);
      await env.isar.writeTxn(() => env.isar.bikes.put(bike));

      await BikeDataRepair(env.isar).movePapersToDealerFields();

      final b = (await env.isar.bikes.get(bike.id))!;
      expect(b.dealerPapersPromisedDate, DateTime(2026, 5, 5));
      expect(b.isDealerPapersCollected, isFalse);
      expect(b.customerPapersPromisedDate, isNull);
    });

    test('leaves sold bikes alone', () async {
      final bike = await env.addBike(status: BikeStatusEnum.sold);
      bike.isCustomerPapersDelivered = true;
      await env.isar.writeTxn(() => env.isar.bikes.put(bike));

      await BikeDataRepair(env.isar).movePapersToDealerFields();

      final b = (await env.isar.bikes.get(bike.id))!;
      expect(b.isCustomerPapersDelivered, isTrue);
      expect(b.isDealerPapersCollected, isFalse);
    });
  });

  group('InventoryController.loadBikes', () {
    test('does not rewrite maker / horse-power on load', () async {
      // HP "Other" used to be swapped with the maker on every load
      final bike = await env.addBike(maker: 'Honda', hp: 'Other');
      final controller = InventoryController();

      // (an even number of loads would hide the flip-flop)
      await controller.loadBikes();

      final b = (await env.isar.bikes.get(bike.id))!;
      expect(b.model, 'Honda');
      expect(b.brand, 'Other');
    });

    test('does not write absolute paths into the DB', () async {
      final bike = await env.addBike(imageFilename: 'bike_ENG1.jpg');
      final controller = InventoryController();
      await controller.loadBikes();

      final loaded = controller.bikes.single;
      loaded.cashSalePrice = 1; // any later save of the loaded object
      await env.isar.writeTxn(() => env.isar.bikes.put(loaded));

      expect((await env.isar.bikes.get(bike.id))!.imageFilename, 'bike_ENG1.jpg');
    });
  });
}
