import 'package:http/http.dart' as http;

/// Gets the signed-in user's Firebase ID token; [refresh] asks Firebase for
/// a new one. Null when nobody is signed in.
typedef IdTokenSource = Future<String?> Function({bool refresh});

class NotSignedInException implements Exception {
  const NotSignedInException();
  @override
  String toString() => 'Not signed in to the online account.';
}

/// An [http.Client] that calls Firestore as the signed-in user, so the
/// security rules apply (the developer tools use a service account instead).
/// An expired token (401) is refreshed once and the request sent again; so
/// is a refused one (403): after a restart Firebase may hand back a saved
/// token made before the login got its workspace claims.
class IdTokenClient extends http.BaseClient {
  IdTokenClient(this._inner, {required this.token});

  final http.Client _inner;
  final IdTokenSource token;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    // Kept so the request can be sent again after a refresh.
    final body = request is http.Request ? request.bodyBytes : null;
    final first = await _send(request, body, refresh: false);
    if ((first.statusCode != 401 && first.statusCode != 403) || body == null) return first;
    await first.stream.drain<void>();
    return _send(request, body, refresh: true);
  }

  Future<http.StreamedResponse> _send(http.BaseRequest original, List<int>? body, {required bool refresh}) async {
    final t = await token(refresh: refresh);
    if (t == null || t.isEmpty) throw const NotSignedInException();
    final http.BaseRequest r;
    if (body != null) {
      r = http.Request(original.method, original.url)
        ..headers.addAll(original.headers)
        ..bodyBytes = body;
    } else {
      r = original;
    }
    r.headers['authorization'] = 'Bearer $t';
    return _inner.send(r);
  }

  @override
  void close() => _inner.close();
}
// Authored by: Moazzam Samoo
