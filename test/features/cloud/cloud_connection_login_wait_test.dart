import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';

/// At start Firebase on Windows brings the saved login back a moment after
/// the app asks: the first cloud calls wait for it instead of failing with
/// "Not signed in" (and the subscription waiting 6 hours for the next try).
void main() {
  test('signed in already: no wait', () async {
    expect(await CloudConnection.signedInUser(() => 'u1', const Stream.empty()), 'u1');
  });

  test('the login comes back a moment later: it is used', () async {
    final changes = StreamController<String?>();
    String? current;
    final f = CloudConnection.signedInUser(() => current, changes.stream);
    changes.add(null);
    current = 'u1';
    changes.add('u1');
    expect(await f, 'u1');
    await changes.close();
  });

  test('nobody signed in: null after the wait', () async {
    final changes = StreamController<String?>();
    expect(
        await CloudConnection.signedInUser(() => null, changes.stream, wait: const Duration(milliseconds: 20)),
        isNull);
    await changes.close();
  });
}
// Authored by: Moazzam Samoo
