import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:tahir_showroom/app/data/models/bike.dart';

import '../helpers/test_env.dart';

/// Factory reset empties the database and holds the cloud publish, so an
/// empty PC never deletes the showroom's online copy by itself.
void main() {
  late TestEnv env;
  setUp(() async => env = await TestEnv.create());
  tearDown(() => env.dispose());

  test('factory reset clears the data and holds the cloud publish', () async {
    await env.addBike();
    await env.isarService.clearAllData();
    expect(await env.isar.bikes.where().count(), 0);
    expect(await env.fileService.cloudPublishHoldMarker.readAsString(), 'factory reset');
  });
}
// Authored by: Moazzam Samoo
