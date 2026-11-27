import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/utils/app_shutdown.dart';

import '../helpers/test_env.dart';

void main() {
  test('closeDatabase closes the open Isar instance', () async {
    final env = await TestEnv.create();
    expect(env.isar.isOpen, isTrue);

    await AppShutdown.closeDatabase();

    expect(env.isar.isOpen, isFalse);
    await env.dispose();
  });

  test('closeDatabase is safe when nothing is registered', () async {
    await AppShutdown.closeDatabase();
  });
}
