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
  group('every request leaves with its length (no chunked body: N10/N11)', () {
    // googleapis_auth passes each request on as a stream without a length;
    // dart:io then sends it chunked, even a GET, and Google's front end
    // answered a later call on the same connection with a 400 page.
    test('a GET without a length is sent with length 0', () async {
      late http.BaseRequest seen;
      late List<int> body;
      final c = FixedLengthClient(_Fake((r) async {
        seen = r;
        body = await r.finalize().toBytes();
        return http.StreamedResponse(const Stream.empty(), 200);
      }));
      final streamed = http.StreamedRequest('GET', Uri.parse('https://x/doc'))..headers['authorization'] = 'Bearer t';
      unawaited(streamed.sink.close());
      await c.send(streamed);
      expect((seen.method, seen.contentLength, body.length, seen.headers['authorization']), ('GET', 0, 0, 'Bearer t'));
    });

    test('a PATCH body is passed on whole, with its length', () async {
      late http.BaseRequest seen;
      late String body;
      final c = FixedLengthClient(_Fake((r) async {
        seen = r;
        body = await r.finalize().bytesToString();
        return http.StreamedResponse(const Stream.empty(), 200);
      }));
      final streamed = http.StreamedRequest('PATCH', Uri.parse('https://x/doc?a=1'));
      streamed.sink.add('{"fields":'.codeUnits);
      streamed.sink.add('{}}'.codeUnits);
      unawaited(streamed.sink.close());
      await c.send(streamed);
      expect((seen.method, seen.url.query, seen.contentLength, body), ('PATCH', 'a=1', 13, '{"fields":{}}'));
    });
  });
}

class _Fake extends http.BaseClient {
  _Fake(this.answer);
  final Future<http.StreamedResponse> Function(http.BaseRequest) answer;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => answer(request);
}
// Authored by: Moazzam Samoo
