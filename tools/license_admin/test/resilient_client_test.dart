import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:license_admin/license_admin.dart';
import 'package:test/test.dart';

/// The License Manager hung for ever when a kept-alive connection to Google
/// broke ("unsolicited response without request", 2026-12-06): every call
/// now has a time limit, and a read is tried once more on a broken line.
void main() {
  test('a call that never answers ends with a plain message', () async {
    final c = ResilientClient(_Fake((_) => Completer<http.StreamedResponse>().future),
        timeout: const Duration(milliseconds: 50));
    await expectLater(
        c.get(Uri.parse('https://x/doc')),
        throwsA(isA<OnlineTimeoutException>()
            .having((e) => '$e', 'message', contains('did not answer'))));
  });

  test('a read on a broken connection is tried once more', () async {
    var calls = 0;
    final c = ResilientClient(_Fake((_) async {
      if (calls++ == 0) throw const HttpException('Unexpected response (unsolicited response without request)');
      return http.StreamedResponse(Stream.value([111, 107]), 200);
    }));
    final r = await c.get(Uri.parse('https://x/doc'));
    expect((r.statusCode, r.body, calls), (200, 'ok', 2));
  });

  test('a write is never sent twice by itself (it may have arrived)', () async {
    var calls = 0;
    final c = ResilientClient(_Fake((_) async {
      calls++;
      throw const HttpException('connection closed');
    }));
    await expectLater(c.post(Uri.parse('https://x/commit'), body: '{}'), throwsA(isA<HttpException>()));
    expect(calls, 1);
  });
}

class _Fake extends http.BaseClient {
  _Fake(this.answer);
  final Future<http.StreamedResponse> Function(http.BaseRequest) answer;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => answer(request);
}
// Authored by: Moazzam Samoo
