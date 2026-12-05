import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:tahir_showroom/app/features/cloud/data/cloud_connection.dart';

void main() {
  test('the sync store calls this app\'s Firestore as the signed-in owner', () async {
    final seen = <http.BaseRequest>[];
    final store = CloudConnection.storeWith(
      ({bool refresh = false}) async => 'owner-token',
      client: MockClient((r) async {
        seen.add(r);
        return http.Response('{"fields": {"changeSeq": {"integerValue": "7"}}}', 200);
      }),
    );
    expect(await store.changeSeq('ws-abc123'), 7);
    final r = seen.single;
    expect(r.headers['authorization'], 'Bearer owner-token');
    expect(r.url.path,
        '/v1/projects/showroom-management-syst-6a941/databases/(default)/documents/workspaces/ws-abc123');
  });
}
// Authored by: Moazzam Samoo
