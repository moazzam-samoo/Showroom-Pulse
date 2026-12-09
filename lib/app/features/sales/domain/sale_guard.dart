import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';

/// The bike chosen on the New Sale screen is no longer in stock.
class BikeNotAvailableException implements Exception {
  final String message;
  BikeNotAvailableException(this.message);
  @override
  String toString() => message;
}

/// Re-reads the bike inside the sale's write transaction and makes sure it
/// is still in stock. Returns the fresh copy, which the sale must use
/// instead of the object held by the screen.
Future<Bike> claimBikeForSaleInTxn(Isar isar, int bikeId) async {
  final bike = await isar.bikes.get(bikeId);
  if (bike == null) {
    throw BikeNotAvailableException('This bike no longer exists. Please choose another bike.');
  }
  if (bike.status != BikeStatusEnum.available) {
    throw BikeNotAvailableException(
        '${bike.model} ${bike.brand} (Engine ${bike.engineNumber}) has already been sold. Please choose another bike.');
  }
  return bike;
}

// Authored by: Moazzam Samoo
