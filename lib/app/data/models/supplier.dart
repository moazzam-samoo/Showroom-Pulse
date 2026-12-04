import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/sync_key.dart';
import 'package:tahir_showroom/app/data/models/purchase_batch.dart';

part 'supplier.g.dart';

@collection
class Supplier with SyncKeyed {
  Id id = Isar.autoIncrement;

  late String name;
  
  // Not unique at the DB level: CNIC is optional (empty for many dealers).
  // Uniqueness of non-empty CNICs is enforced by SupplierService.
  @Index()
  late String cnic;
  
  late String phone;
  
  String? profilePicFilename; // Stored in Media/Suppliers/{Name}/Profile/
  String? cnicPicFilename;    // Stored in Media/Suppliers/{Name}/CNIC/

  @Backlink(to: 'supplier')
  final batches = IsarLinks<PurchaseBatch>();
}
