import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tahir_showroom/app/features/cloud/domain/cloud_status_service.dart';
import 'package:tahir_showroom/app/features/cloud/domain/phone_pairing.dart';
import 'package:tahir_showroom/app/features/cloud/presentation/controllers/cloud_subscription_controller.dart';

/// A phone that removes itself (Sign Out, Forgot PIN) disappears from
/// Settings → Cloud → Phones by itself while the screen is open.
void main() {
  late List<PairedPhone> phones;
  late int lists;
  late List<void Function(Timer)> ticks;
  late List<_Timer> timers;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    phones = [
      PairedPhone.fromDoc('p1', const {'name': 'SM-A175F', 'status': 'active'}),
      PairedPhone.fromDoc('p2', const {'name': 'Pixel 7', 'status': 'active'}),
    ];
    lists = 0;
    ticks = [];
    timers = [];
  });
  tearDown(Get.reset);

  CloudSubscriptionController make() => Get.put(CloudSubscriptionController(
        status: CloudStatusService(read: (_) async => null, every: null),
        backUp: () async => 'x',
        turnOff: () async {},
        listPhones: () async {
          lists++;
          return phones;
        },
        phonesTimer: (d, f) {
          expect(d, const Duration(seconds: 30));
          ticks.add(f);
          final t = _Timer();
          timers.add(t);
          return t;
        },
      ));

  test('the phones list is read again every 30 s: a phone that removed itself goes away', () async {
    final c = make();
    await c.loadPhones();
    expect(c.phones.map((p) => p.uid), ['p1', 'p2']);

    phones = [phones.first, PairedPhone.fromDoc('p2', const {'name': 'Pixel 7', 'status': 'revoked'})];
    ticks.single(_Timer());
    await pumpEventQueue();
    expect(c.phones.map((p) => p.uid), ['p1']);
    expect(lists, 2);
  });

  test('closing the screen stops the timer', () {
    make();
    Get.delete<CloudSubscriptionController>();
    expect(timers.single.cancelled, isTrue);
  });
}

class _Timer implements Timer {
  bool cancelled = false;
  @override
  void cancel() => cancelled = true;
  @override
  bool get isActive => !cancelled;
  @override
  int get tick => 0;
}
// Authored by: Moazzam Samoo
