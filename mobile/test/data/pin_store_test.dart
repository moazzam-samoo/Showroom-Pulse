import 'package:flutter_test/flutter_test.dart';
import 'package:showroom_pulse_mobile/data/pin_store.dart';

void main() {
  late MemorySecretStore secrets;
  late PinStore pins;

  setUp(() {
    secrets = MemorySecretStore();
    pins = PinStore(secrets, iterations: 1000);
  });

  test('stores a salted hash, not the PIN', () async {
    expect(await pins.isSet, isFalse);
    await pins.save('4821');
    final stored = secrets.values.values.single;
    expect(stored, isNot(contains('4821')));
    expect(stored, startsWith('v1\$1000\$'));
    expect(stored.split('\$'), hasLength(4));

    // Same PIN again: a new salt, so a different hash.
    await pins.save('4821');
    expect(secrets.values.values.single, isNot(stored));
    expect(await pins.isSet, isTrue);
  });

  test('verify true/false', () async {
    await pins.save('4821');
    expect(await pins.verify('4821'), isTrue);
    expect(await pins.verify('4822'), isFalse);
    expect(await pins.verify(''), isFalse);
  });

  test('verify is false when no PIN is set or the value is damaged', () async {
    expect(await pins.verify('4821'), isFalse);
    secrets.values[PinStore.key] = 'garbage';
    expect(await pins.verify('4821'), isFalse);
  });

  test('clear removes it', () async {
    await pins.save('4821');
    await pins.clear();
    expect(await pins.isSet, isFalse);
    expect(secrets.values, isEmpty);
    expect(await pins.verify('4821'), isFalse);
  });
}
// Authored by: Moazzam Samoo
