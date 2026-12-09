import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:showroom_sync/showroom_sync.dart';

import 'codec.dart';

/// [SyncStore] on Cloud Firestore over REST, with the layout of
/// docs/plans/spike-s3-sync.md:
///
/// ```
/// {root}/workspaces/{wid}                      changeSeq, publishedSeq, pcSeenAt, pcCloudOn, proofState, proofAt
/// {root}/workspaces/{wid}/commands/{uid}       create-only, status
/// {root}/workspaces/{wid}/records/{type}_{uid} seq, deleted, data
/// ```
///
/// [root] is empty in production and `sync_spike/<run>` for the spike, so
/// tests never touch real data. Reads and writes are counted for the cost
/// estimate.
class FirestoreSyncStore implements SyncStore, WorkspaceStatusWriter {
  FirestoreSyncStore(this._client,
      {required this.projectId, this.root = '', this.host = 'https://firestore.googleapis.com'});

  final http.Client _client;
  final String projectId;
  final String root;

  /// `http://127.0.0.1:8085` for the emulator (tests only).
  final String host;

  /// Billed document reads and writes since the store was made.
  int reads = 0;
  int writes = 0;

  /// Commits refused because another writer moved the workspace in between.
  int conflictRetries = 0;

  /// Workspaces this store wrote to (for cleanup).
  final touched = <String>{};

  String get _db => 'projects/$projectId/databases/(default)/documents';

  /// Full document name of [rel] inside workspace [ws] ('' = the workspace).
  String docName(String ws, String rel) {
    final base = [if (root.isNotEmpty) root, 'workspaces', ws].join('/');
    return '$_db/$base${rel.isEmpty ? '' : '/$rel'}';
  }

  Uri _url(String name, [String verb = '']) =>
      Uri.parse('$host/v1/$name$verb');

  Future<http.Response> _call(Future<http.Response> Function() send, String what) async {
    final http.Response r;
    try {
      r = await send().timeout(const Duration(seconds: 30));
    } on SocketException catch (e) {
      throw SyncNetworkException('$what: $e');
    } on http.ClientException catch (e) {
      throw SyncNetworkException('$what: $e');
    } on TimeoutException {
      throw SyncNetworkException('$what: timed out');
    }
    if (const {429, 500, 502, 503, 504}.contains(r.statusCode)) {
      throw SyncNetworkException.http('$what: HTTP ${r.statusCode}', r.statusCode);
    }
    return r;
  }

  Future<http.Response> _post(String name, String verb, Object body, String what) => _call(
      () => _client.post(_url(name, verb),
          headers: {'content-type': 'application/json'}, body: jsonEncode(body)),
      what);

  static String _errorStatus(http.Response r) {
    try {
      return ((jsonDecode(r.body) as Map)['error'] as Map)['status'] as String? ?? '';
    } catch (_) {
      return '';
    }
  }

  Never _fail(http.Response r, String what) => throw FirestoreException(r.statusCode, r.body, what);

  // ---- commands ----

  @override
  Future<bool> createCommand(String workspace, SyncCommand command) async {
    touched.add(workspace);
    final r = await _post(_db, ':commit', {
      'writes': [
        {
          'update': {
            'name': docName(workspace, 'commands/${command.uid}'),
            'fields': FirestoreCodec.encodeFields({
              'type': command.type,
              'schemaVersion': command.schemaVersion,
              'branchId': command.branchId,
              'deviceId': command.deviceId,
              'payload': command.payload,
              'clientTime': command.clientTime,
              'status': CommandStatus.pending.name,
            }),
          },
          'currentDocument': {'exists': false},
          'updateTransforms': [
            {'fieldPath': 'createdAt', 'setToServerValue': 'REQUEST_TIME'},
          ],
        },
      ],
    }, 'create command ${command.uid}');
    if (r.statusCode == 200) {
      writes++;
      return true;
    }
    final status = _errorStatus(r);
    if (status == 'ALREADY_EXISTS' || status == 'FAILED_PRECONDITION') return false;
    _fail(r, 'create command ${command.uid}');
  }

  static SyncCommand _commandFrom(Map<String, dynamic> doc) {
    final name = doc['name'] as String;
    final f = FirestoreCodec.decodeFields(doc['fields'] as Map<String, dynamic>?);
    return SyncCommand(
      uid: name.substring(name.lastIndexOf('/') + 1),
      type: f['type'] as String,
      schemaVersion: f['schemaVersion'] as int,
      branchId: f['branchId'] as String,
      deviceId: f['deviceId'] as String,
      payload: (f['payload'] as Map?)?.cast<String, Object?>() ?? const {},
      clientTime: f['clientTime'] as DateTime,
      status: CommandStatus.values.byName(f['status'] as String),
      reason: f['reason'] as String?,
      appliedSeq: f['appliedSeq'] as int?,
    );
  }

  @override
  Future<SyncCommand?> command(String workspace, String uid) async {
    final r = await _call(() => _client.get(_url(docName(workspace, 'commands/$uid'))), 'read command $uid');
    reads++;
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _fail(r, 'read command $uid');
    return _commandFrom(jsonDecode(r.body) as Map<String, dynamic>);
  }

  Future<List<Map<String, dynamic>>> _query(String workspace, Map<String, Object?> query, String what) async {
    final r = await _post(docName(workspace, ''), ':runQuery', {'structuredQuery': query}, what);
    if (r.statusCode != 200) _fail(r, what);
    final docs = [
      for (final row in jsonDecode(r.body) as List)
        if ((row as Map)['document'] != null) row['document'] as Map<String, dynamic>,
    ];
    reads += max(1, docs.length); // a query costs at least one read
    return docs;
  }

  static Map<String, Object?> _eq(String field, Object value) => {
        'fieldFilter': {'field': {'fieldPath': field}, 'op': 'EQUAL', 'value': FirestoreCodec.encode(value)},
      };

  /// Two equality filters need no composite index; the order is sorted here.
  @override
  Future<List<SyncCommand>> pendingCommands(String workspace, String branchId) async {
    final docs = await _query(workspace, {
      'from': [
        {'collectionId': 'commands'},
      ],
      'where': {
        'compositeFilter': {
          'op': 'AND',
          'filters': [_eq('branchId', branchId), _eq('status', CommandStatus.pending.name)],
        },
      },
    }, 'pending commands');
    final created = {
      for (final d in docs)
        d['name']: FirestoreCodec.decodeFields(d['fields'] as Map<String, dynamic>?)['createdAt'] as DateTime?,
    };
    docs.sort((a, b) {
      final ta = created[a['name']], tb = created[b['name']];
      return (ta ?? DateTime(0)).compareTo(tb ?? DateTime(0));
    });
    return docs.map(_commandFrom).toList();
  }

  // ---- apply (optimistic commit) ----
  //
  // An owner's login may not open a read-write transaction over REST (403
  // under security rules), so apply and publish read the documents, then
  // commit with their updateTime as precondition. A commit is atomic; if
  // another writer moved a document in between, the precondition fails.

  /// The document [name], or null when it does not exist.
  Future<Map<String, dynamic>?> _readDoc(String name, String what) async {
    final r = await _call(() => _client.get(_url(name)), what);
    reads++;
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) _fail(r, what);
    return jsonDecode(r.body) as Map<String, dynamic>;
  }

  static int _seqOf(Map<String, dynamic>? doc) =>
      FirestoreCodec.decodeFields(doc?['fields'] as Map<String, dynamic>?)['changeSeq'] as int? ?? 0;

  /// Precondition: [doc] is still the version that was read.
  static Map<String, Object?> _unchanged(Map<String, dynamic>? doc) =>
      doc == null ? {'exists': false} : {'updateTime': doc['updateTime']};

  /// A precondition failed: someone wrote in between.
  static bool _moved(http.Response r) =>
      const {'FAILED_PRECONDITION', 'ABORTED', 'ALREADY_EXISTS', 'NOT_FOUND'}.contains(_errorStatus(r));

  @override
  Future<int> applyCommand(String workspace, String uid, List<SyncRecord> records) async {
    touched.add(workspace);
    final wsName = docName(workspace, '');
    final cmdName = docName(workspace, 'commands/$uid');
    for (var attempt = 0;; attempt++) {
      final cmdDoc = await _readDoc(cmdName, 'read for apply $uid');
      if (cmdDoc == null) throw StateError('No command $uid');
      final cmd = _commandFrom(cmdDoc);
      if (cmd.status == CommandStatus.applied) return cmd.appliedSeq!;
      if (cmd.status == CommandStatus.rejected) throw StateError('Command $uid was rejected');
      final wsDoc = await _readDoc(wsName, 'read for apply $uid');
      var seq = _seqOf(wsDoc);

      final w = <Map<String, Object?>>[];
      for (final rec in records) {
        seq++;
        w.add({
          'update': {
            'name': docName(workspace, 'records/${rec.key}'),
            'fields': FirestoreCodec.encodeFields({
              'type': rec.type,
              'uid': rec.uid,
              'branchId': rec.branchId,
              'seq': seq,
              'deleted': rec.deleted,
              'data': rec.data,
            }),
          },
        });
      }
      w.add({
        'update': {
          'name': cmdName,
          'fields': FirestoreCodec.encodeFields({'status': CommandStatus.applied.name, 'appliedSeq': seq}),
        },
        'updateMask': {
          'fieldPaths': ['status', 'appliedSeq'],
        },
        'currentDocument': _unchanged(cmdDoc),
        'updateTransforms': [
          {'fieldPath': 'appliedAt', 'setToServerValue': 'REQUEST_TIME'},
        ],
      });
      w.add({
        'update': {'name': wsName, 'fields': FirestoreCodec.encodeFields({'changeSeq': seq})},
        'updateMask': {
          'fieldPaths': ['changeSeq'],
        },
        'currentDocument': _unchanged(wsDoc),
      });

      final commit = await _post(_db, ':commit', {'writes': w}, 'apply $uid');
      if (commit.statusCode == 200) {
        writes += w.length;
        return seq;
      }
      if (_moved(commit) && attempt < 20) {
        conflictRetries++;
        await Future<void>.delayed(Duration(milliseconds: 50 * (attempt + 1) + Random().nextInt(100)));
        continue;
      }
      _fail(commit, 'apply $uid');
    }
  }

  @override
  Future<void> rejectCommand(String workspace, String uid, String reason) async {
    touched.add(workspace);
    final what = 'reject $uid';
    final current = await command(workspace, uid);
    if (current == null) throw StateError('No command $uid');
    if (current.status != CommandStatus.pending) return;
    final r = await _post(_db, ':commit', {
      'writes': [
        {
          'update': {
            'name': docName(workspace, 'commands/$uid'),
            'fields': FirestoreCodec.encodeFields({'status': CommandStatus.rejected.name, 'reason': reason}),
          },
          'updateMask': {
            'fieldPaths': ['status', 'reason'],
          },
          'currentDocument': {'exists': true},
        },
      ],
    }, what);
    if (r.statusCode != 200) _fail(r, what);
    writes++;
  }

  // ---- R1: direct publish by the only writer ----

  @override
  Future<int> changeSeq(String workspace) async => _seqOf(await _readDoc(docName(workspace, ''), 'read workspace'));

  @override
  Future<int> publish(String workspace, List<SyncRecord> records, {required int afterSeq}) async {
    touched.add(workspace);
    final wsName = docName(workspace, '');
    final wsDoc = await _readDoc(wsName, 'read for publish');
    final current = _seqOf(wsDoc);
    if (current != afterSeq) throw SeqConflictException(current);
    if (records.isEmpty) return afterSeq;
    var seq = afterSeq;
    final w = <Map<String, Object?>>[
      for (final rec in records)
        {
          'update': {
            'name': docName(workspace, 'records/${rec.key}'),
            'fields': FirestoreCodec.encodeFields({
              'type': rec.type,
              'uid': rec.uid,
              'branchId': rec.branchId,
              'seq': ++seq,
              'deleted': rec.deleted,
              'data': rec.data,
            }),
          },
        },
      {
        'update': {'name': wsName, 'fields': FirestoreCodec.encodeFields({'changeSeq': seq})},
        'updateMask': {
          'fieldPaths': ['changeSeq'],
        },
        'currentDocument': _unchanged(wsDoc),
      },
    ];
    final commit = await _post(_db, ':commit', {'writes': w}, 'publish');
    if (commit.statusCode == 200) {
      writes += w.length;
      return seq;
    }
    if (_moved(commit)) {
      conflictRetries++;
      throw SeqConflictException(await changeSeq(workspace));
    }
    _fail(commit, 'publish');
  }

  // ---- R1: heartbeat and status for the phone ----

  @override
  Future<void> writeHeartbeat(String workspace, {required int? publishedSeq}) => _writeWorkspace(
        workspace,
        {'pcCloudOn': true, if (publishedSeq != null) 'publishedSeq': publishedSeq},
        serverTime: 'pcSeenAt',
        what: 'heartbeat',
      );

  @override
  Future<void> writeStatus(String workspace, {bool? cloudOn, String? proofState}) {
    if (proofState != null && !WorkspaceStatusWriter.proofStates.contains(proofState)) {
      throw ArgumentError.value(proofState, 'proofState');
    }
    return _writeWorkspace(
      workspace,
      {if (cloudOn != null) 'pcCloudOn': cloudOn, if (proofState != null) 'proofState': proofState},
      serverTime: proofState == null ? null : 'proofAt',
      what: 'status',
    );
  }

  /// Updates only [fields] (and [serverTime]) of an existing workspace
  /// document: the rules allow its create with `changeSeq` only.
  Future<void> _writeWorkspace(String workspace, Map<String, Object?> fields,
      {String? serverTime, required String what}) async {
    final r = await _post(_db, ':commit', {
      'writes': [
        {
          'update': {'name': docName(workspace, ''), 'fields': FirestoreCodec.encodeFields(fields)},
          'updateMask': {'fieldPaths': fields.keys.toList()},
          if (serverTime != null)
            'updateTransforms': [
              {'fieldPath': serverTime, 'setToServerValue': 'REQUEST_TIME'},
            ],
          'currentDocument': {'exists': true},
        },
      ],
    }, what);
    if (r.statusCode != 200) _fail(r, what);
    writes++;
  }

  // ---- pull ----

  /// `seq > n orderBy seq` uses the automatic single-field index. Filtering
  /// by branch as well needs a composite index (branchId, seq), which the
  /// spike does not create.
  @override
  Future<List<SyncRecord>> changesAfter(String workspace, int seq,
      {int limit = 500, Set<String>? branches}) async {
    if (branches != null) {
      throw UnsupportedError('Branch filter needs a composite index (branchId, seq)');
    }
    final docs = await _query(workspace, {
      'from': [
        {'collectionId': 'records'},
      ],
      'where': {
        'fieldFilter': {'field': {'fieldPath': 'seq'}, 'op': 'GREATER_THAN', 'value': FirestoreCodec.encode(seq)},
      },
      'orderBy': [
        {'field': {'fieldPath': 'seq'}, 'direction': 'ASCENDING'},
      ],
      'limit': limit,
    }, 'changes after $seq');
    return [
      for (final d in docs)
        () {
          final f = FirestoreCodec.decodeFields(d['fields'] as Map<String, dynamic>?);
          return SyncRecord(
            type: f['type'] as String,
            uid: f['uid'] as String,
            branchId: f['branchId'] as String,
            data: (f['data'] as Map?)?.cast<String, Object?>() ?? const {},
            seq: f['seq'] as int,
            deleted: f['deleted'] as bool? ?? false,
          );
        }(),
    ];
  }

  // ---- cleanup ----

  /// Deletes every command, record and workspace document this store wrote.
  /// Returns the number of documents deleted.
  Future<int> deleteTouched() async {
    var deleted = 0;
    for (final ws in touched) {
      final names = <String>[];
      for (final c in ['commands', 'records']) {
        final docs = await _query(ws, {
          'from': [
            {'collectionId': c},
          ],
          'select': {'fields': <Object>[]},
        }, 'list $c');
        names.addAll(docs.map((d) => d['name'] as String));
      }
      names.add(docName(ws, ''));
      for (var i = 0; i < names.length; i += 400) {
        final chunk = names.sublist(i, min(i + 400, names.length));
        final r = await _post(_db, ':commit', {
          'writes': [for (final n in chunk) {'delete': n}],
        }, 'cleanup $ws');
        if (r.statusCode != 200) _fail(r, 'cleanup $ws');
        deleted += chunk.length;
      }
    }
    return deleted;
  }

  /// Documents still under the workspace (to check the cleanup).
  Future<int> countLeft(String workspace) async {
    var n = 0;
    for (final c in ['commands', 'records']) {
      final docs = await _query(workspace, {
        'from': [
          {'collectionId': c},
        ],
        'select': {'fields': <Object>[]},
      }, 'count $c');
      n += docs.length;
    }
    final r = await _call(() => _client.get(_url(docName(workspace, ''))), 'read workspace');
    if (r.statusCode == 200) n++;
    return n;
  }
}
// Authored by: Moazzam Samoo
