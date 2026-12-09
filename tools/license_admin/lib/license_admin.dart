import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:googleapis_auth/auth_io.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:showroom_license/showroom_license.dart';

import 'firestore_rest.dart';

export 'firestore_rest.dart';

/// Creates a new signing key in [file]. Refuses to overwrite: a lost or
/// replaced key cannot renew the licenses already issued.
LicenseKeys createKeyFile(File file) {
  if (file.existsSync()) {
    throw StateError('${file.path} already exists. Refusing to overwrite the signing key.');
  }
  final keys = LicenseKeys.generate();
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(keys.privateKey);
  return keys;
}

DateTime _utcDate(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// [until] is `YYYY-MM-DD`, `+<n>d` (days) or `+<n>m` (months) from [today].
DateTime parseUntil(String until, DateTime today) {
  if (until.trim() == 'lifetime') return LicenseData.lifetimeUntil;
  final base = _utcDate(today);
  final rel = RegExp(r'^\+(\d+)([dm])$').firstMatch(until.trim());
  if (rel != null) {
    final n = int.parse(rel.group(1)!);
    if (rel.group(2) == 'd') return base.add(Duration(days: n));
    final monthIndex = base.month - 1 + n;
    final year = base.year + monthIndex ~/ 12;
    final month = monthIndex % 12 + 1;
    final lastDay = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, min(base.day, lastDay));
  }
  final abs = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(until.trim());
  if (abs == null) {
    throw ArgumentError('Use YYYY-MM-DD, +<days>d, +<months>m or lifetime for --until (got "$until").');
  }
  return DateTime.utc(int.parse(abs.group(1)!), int.parse(abs.group(2)!),
      int.parse(abs.group(3)!));
}

LicenseData buildLicense({
  required String showroom,
  required List<String> devices,
  required String until,
  LicensePlan plan = LicensePlan.offline,
  int branches = 1,
  List<String> features = const [],
  String? licenseId,
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final ids = devices
      .map(LicenseData.normalizeDevice)
      .where((d) => d.isNotEmpty)
      .toSet()
      .toList();
  if (ids.isEmpty) throw ArgumentError('Give at least one --device (the PC id shown in the app).');
  if (showroom.trim().isEmpty) throw ArgumentError('Give the --showroom name.');
  if (branches < 1) throw ArgumentError('--branches must be 1 or more.');
  final validUntil = parseUntil(until, now);
  final issued = _utcDate(now);
  if (validUntil.isBefore(issued.subtract(const Duration(days: 60)))) {
    throw ArgumentError('--until is far in the past. Check the date.');
  }
  String two(int v) => v.toString().padLeft(2, '0');
  final random = Random.secure();
  final id = licenseId ??
      'LIC-${issued.year}${two(issued.month)}${two(issued.day)}-'
          '${List.generate(4, (_) => random.nextInt(16).toRadixString(16)).join().toUpperCase()}';
  return LicenseData(
    licenseId: id,
    showroom: showroom.trim(),
    devices: ids,
    plan: plan,
    branches: branches,
    features: features,
    issuedAt: issued,
    validUntil: validUntil,
  );
}

/// Writes the license to `licenses/<device id>` for each PC. The app reads
/// that document on start and every 6 hours, so a renewal arrives by itself.
Future<void> publishLicense(
  DocStore store, {
  required String token,
  required LicenseData data,
}) async {
  final json = data.toJson();
  for (final device in data.devices) {
    await store.set('licenses/$device', {
      'token': token,
      'licenseId': data.licenseId,
      'showroom': data.showroom,
      'until': json['until'],
      'updatedAt': DateTime.now().toUtc(),
    });
  }
}

/// Connects to Firestore with a service account key file.
Future<({FirestoreRest store, http.Client client, String projectId})>
    connectFirestore(File serviceAccount) async {
  final json = jsonDecode(await serviceAccount.readAsString()) as Map<String, dynamic>;
  final projectId = json['project_id'] as String;
  // Idle connections are closed soon: Google may drop one that is kept
  // alive, and the next call on it never gets its answer.
  final io = HttpClient()
    ..idleTimeout = const Duration(seconds: 3)
    ..connectionTimeout = const Duration(seconds: 15);
  final client = ResilientClient(await clientViaServiceAccount(
    ServiceAccountCredentials.fromJson(json),
    // Firestore, and Firebase Auth admin calls (trial approval, claims).
    const ['https://www.googleapis.com/auth/cloud-platform'],
    baseClient: FixedLengthClient(IOClient(io)),
  ));
  return (store: FirestoreRest(client, projectId: projectId), client: client, projectId: projectId);
}

/// Sends every request with its length. googleapis_auth passes requests on
/// as streams without one, and dart:io then sends them chunked, even a GET;
/// Google's front end answered a later call on the same kept-alive
/// connection with a 400 page, and its real answer came "unsolicited".
class FixedLengthClient extends http.BaseClient {
  FixedLengthClient(this._inner);
  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    final r = http.Request(request.method, request.url)
      ..followRedirects = request.followRedirects
      ..maxRedirects = request.maxRedirects
      ..persistentConnection = request.persistentConnection
      ..headers.addAll(request.headers)
      ..bodyBytes = bytes;
    r.headers.remove('transfer-encoding');
    return _inner.send(r);
  }

  @override
  void close() => _inner.close();
}

/// No answer in time from Google (the internet or a broken connection).
class OnlineTimeoutException implements Exception {
  const OnlineTimeoutException();
  @override
  String toString() => 'The online service did not answer in time. Check the internet and try again.';
}

/// Every call gets a time limit; a read (GET) that fails on a broken
/// connection is tried once more. A write is never sent twice by itself:
/// it may have arrived (the billing writes are checked, so a press of the
/// button again is safe).
class ResilientClient extends http.BaseClient {
  ResilientClient(this._inner, {this.timeout = const Duration(seconds: 30)});
  final http.Client _inner;
  final Duration timeout;

  Future<http.StreamedResponse> _once(http.BaseRequest request) =>
      _inner.send(request).timeout(timeout, onTimeout: () => throw const OnlineTimeoutException());

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method != 'GET') return _once(request);
    try {
      return await _once(request);
    } on OnlineTimeoutException {
      return _once(_copy(request));
    } on HttpException {
      return _once(_copy(request));
    } on http.ClientException {
      return _once(_copy(request));
    } on SocketException {
      return _once(_copy(request));
    }
  }

  static http.Request _copy(http.BaseRequest r) => http.Request(r.method, r.url)..headers.addAll(r.headers);

  @override
  void close() => _inner.close();
}

/// Can a client app (no login, only the web API key) read `licenses/...`?
/// true: yes; false: the Firestore rule is missing; null: could not tell.
Future<bool?> clientCanReadLicenses(http.Client plainClient,
    {required String projectId, required String apiKey}) async {
  final r = await plainClient.get(Uri.https(
    'firestore.googleapis.com',
    '/v1/projects/$projectId/databases/(default)/documents/licenses/rules-probe',
    {'key': apiKey},
  ));
  if (r.statusCode == 200 || r.statusCode == 404) return true;
  if (r.statusCode == 403) return false;
  return null;
}

/// A human summary of a license for the terminal.
String describe(LicenseData d) => [
      'License   ${d.licenseId}',
      'Showroom  ${d.showroom}',
      'PCs       ${d.devices.join(', ')}',
      'Plan      ${d.plan.name}, ${d.branches} branch(es)',
      'Features  ${d.features.isEmpty ? '-' : d.features.join(', ')}',
      'Issued    ${d.toJson()['issued']}',
      'Valid to  ${d.toJson()['until']} (+${LicensePolicy.graceDays} days grace, then read-only)',
      if (d.suspended) 'Status    SUSPENDED by the provider: read-only now',
    ].join('\n');
// Authored by: Moazzam Samoo
