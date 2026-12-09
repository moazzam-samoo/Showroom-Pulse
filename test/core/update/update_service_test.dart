import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/services/update/update_feed.dart';
import 'package:tahir_showroom/app/core/services/update/update_installer.dart';
import 'package:tahir_showroom/app/core/services/update/update_service.dart';

class _Feed implements ReleaseFeed {
  ReleaseInfo? release;
  Object? error;
  @override
  Future<ReleaseInfo?> latest() async {
    if (error != null) throw error!;
    return release;
  }
}

/// Phase 5 (plan §5, §12.1, §12.8): check, download, verify, backup, hand
/// over to the wrapper, and read its result at the next start.
void main() {
  final keys = LicenseKeys.generate();
  final setupBytes = Uint8List.fromList(List.generate(300000, (i) => i % 251));
  final setupSha = sha256.convert(setupBytes).toString();
  late Directory dir;
  late _Feed feed;
  late List<String> calls;
  late http.Client Function() client;
  var now = DateTime(2026, 12, 10, 10);
  String? busy;
  var closeOk = true;
  Object? backupError;

  ReleaseInfo release({int build = 7, String version = '1.0.7', String status = 'published', int minBuild = 0,
      String? sha, int? size, String? signWith}) {
    final m = UpdateManifest(
      version: version,
      build: build,
      url: 'https://github.com/x/releases/download/v$version/ShowroomPulse_Setup_v$version.exe',
      sizeBytes: size ?? setupBytes.length,
      sha256: sha ?? setupSha,
      minSupportedBuild: minBuild,
    );
    return ReleaseInfo(
      id: 'v$version-b$build',
      manifestText: m.canonical(),
      signature: m.sign(signWith ?? keys.privateKey),
      status: status,
      summary: 'Faster reports',
      whatsNew: const ['Updater'],
    );
  }

  UpdateService make({int installedBuild = 6}) => UpdateService(
        feed: feed,
        client: client,
        paths: UpdatePaths('${dir.path}/update'),
        publicKey: keys.publicKey,
        installedVersion: installedBuild == 7 ? '1.0.7' : '1.0.6',
        installedBuild: installedBuild,
        backup: (v) async {
          calls.add('backup $v');
          if (backupError != null) throw backupError!;
        },
        closeDatabase: () async {
          calls.add('closeDb');
          return closeOk;
        },
        launch: (exe, args) async => calls.add('launch $exe ${args.join(' ')}'),
        exitApp: () async => calls.add('exit'),
        busyReason: () => busy,
        clock: () => now,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('sp_update_');
    feed = _Feed();
    calls = [];
    busy = null;
    closeOk = true;
    backupError = null;
    now = DateTime(2026, 12, 10, 10);
    client = () => MockClient.streaming((req, _) async {
          calls.add('GET ${req.url.host}');
          return http.StreamedResponse(Stream.fromIterable([setupBytes.sublist(0, 100000), setupBytes.sublist(100000)]), 200,
              contentLength: setupBytes.length);
        });
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('check', () {
    test('a newer signed release is offered; the same or no release is up to date', () async {
      final u = make();
      await u.check();
      expect(u.stage.value, UpdateStage.upToDate);
      feed.release = release(build: 6, version: '1.0.6');
      await u.check();
      expect(u.stage.value, UpdateStage.upToDate);
      feed.release = release();
      await u.check();
      expect(u.stage.value, UpdateStage.available);
      expect(u.offer.value!.version, '1.0.7');
      expect(u.pillVisible, isTrue);
      expect(u.lastChecked.value, now);
    });

    test('a release the update key did not sign, or a withdrawn one, is never offered', () async {
      final u = make();
      feed.release = release(signWith: LicenseKeys.generate().privateKey);
      await u.check();
      expect(u.stage.value, UpdateStage.upToDate);
      expect(u.offer.value, isNull);
      feed.release = release(status: 'withdrawn');
      await u.check();
      expect(u.offer.value, isNull);
    });

    test('offline: shown apart from Up to date; daily work is not affected', () async {
      final u = make();
      feed.error = const SocketException('no internet');
      await u.check(manual: true);
      expect(u.stage.value, UpdateStage.offline);
      expect(u.message.value, contains('works as usual'));
      expect(u.pillVisible, isFalse);
    });

    test('✕ hides the pill until a newer build; a required update cannot be hidden', () async {
      feed.release = release();
      final u = make();
      await u.check();
      await u.dismiss();
      expect(u.pillVisible, isFalse);
      expect(make().dismissedBuild.value, 0);
      final again = make();
      await again.check();
      expect(again.pillVisible, isFalse, reason: 'remembered');
      feed.release = release(build: 8, version: '1.0.8');
      await again.check();
      expect(again.pillVisible, isTrue, reason: 'a newer build shows again');
      feed.release = release(build: 9, version: '1.0.9', minBuild: 9);
      await again.check();
      await again.dismiss();
      expect(again.pillVisible, isTrue);
      expect(again.mustUpdate, isTrue);
    });
  });

  group('download', () {
    test('downloads, checks the SHA-256 and is ready; a second check finds it ready', () async {
      feed.release = release();
      final u = make();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.ready);
      expect(u.progress.value, 1.0);
      final file = File(u.paths.setup('1.0.7'));
      expect(file.readAsBytesSync(), setupBytes);
      expect(File(u.paths.partial).existsSync(), isFalse);
      final next = make();
      await next.check();
      expect(next.stage.value, UpdateStage.ready, reason: 'no second download');
    });

    test('a file that does not match the signed SHA-256 is deleted and the step can be retried', () async {
      feed.release = release(sha: 'a' * 64);
      final u = make();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, contains('did not match'));
      expect(File(u.paths.partial).existsSync(), isFalse);
      expect(File(u.paths.setup('1.0.7')).existsSync(), isFalse);
      feed.release = release();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.ready);
    });

    test('a different size from the server is refused before it is saved', () async {
      feed.release = release(size: setupBytes.length - 1);
      final u = make();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, contains('different size'));
    });

    test('a server error or a cut connection fails with Try again', () async {
      client = () => MockClient((_) async => http.Response('no', 503));
      feed.release = release();
      final u = make();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, contains('503'));
      expect(u.pillVisible, isTrue);
    });
  });

  group('restart to update', () {
    Future<UpdateService> ready() async {
      feed.release = release();
      final u = make();
      await u.check();
      await u.download();
      expect(u.stage.value, UpdateStage.ready);
      return u;
    }

    test('backup, job and script written, database closed, wrapper started, app exits', () async {
      final u = await ready();
      await u.restartToUpdate();
      expect(calls.where((c) => !c.startsWith('GET')), [
        'backup 1.0.7',
        'closeDb',
        startsWith('launch cmd /c powershell -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -Command ^& '),
        'exit',
      ]);
      final job = jsonDecode(File(u.paths.job).readAsStringSync()) as Map;
      expect(job['version'], '1.0.7');
      expect(job['sha256'], setupSha);
      expect(job['setup'], u.paths.setup('1.0.7'));
      expect(job['pid'], pid);
      expect(File(u.paths.script).readAsStringSync(), contains("Start-Process -FilePath \$job.app"));
    });

    test('a double click on Restart runs one backup and one install', () async {
      final u = await ready();
      await Future.wait([u.restartToUpdate(), u.restartToUpdate()]);
      expect(calls.where((c) => c.startsWith('backup')), hasLength(1));
      expect(calls.where((c) => c.startsWith('launch')), hasLength(1));
    });

    test('a double click on Download downloads once', () async {
      feed.release = release();
      final u = make();
      await u.check();
      await Future.wait([u.download(), u.download()]);
      expect(calls.where((c) => c.startsWith('GET')), hasLength(1));
      expect(u.stage.value, UpdateStage.ready);
    });

    test('a sale running keeps Restart disabled with the reason', () async {
      final u = await ready();
      busy = 'Finish the current sale first.';
      expect(u.blockedReason, busy);
      await u.restartToUpdate();
      expect(u.stage.value, UpdateStage.ready);
      expect(u.message.value, busy);
      expect(calls.where((c) => c.startsWith('backup') || c.startsWith('launch')), isEmpty);
    });

    test('a failed backup or database close never starts the installer', () async {
      final u = await ready();
      backupError = StateError('disk full');
      await u.restartToUpdate();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, contains('backup before the update failed'));
      expect(calls.where((c) => c.startsWith('launch') || c == 'exit'), isEmpty);

      backupError = null;
      closeOk = false;
      await u.retry();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, contains('database could not be closed'));
      expect(calls.where((c) => c.startsWith('launch') || c == 'exit'), isEmpty);
    });

    test('a setup changed on disk after the check is refused', () async {
      final u = await ready();
      File(u.paths.setup('1.0.7')).writeAsBytesSync([1, 2, 3]);
      await u.restartToUpdate();
      expect(u.stage.value, UpdateStage.failed);
      expect(calls.where((c) => c.startsWith('backup')), isEmpty);
    });
  });

  group('after the install (next start)', () {
    void result(UpdatePaths paths, Map<String, Object> r) {
      Directory(paths.dir).createSync(recursive: true);
      // PowerShell 5 writes a BOM
      File(paths.result).writeAsStringSync('﻿${jsonEncode({'version': '1.0.7', 'build': 7, ...r})}');
      File(paths.job).writeAsStringSync('{}');
    }

    test('success on the new build: Updated to 1.0.7 for 7 days, files cleaned', () async {
      final u = make(installedBuild: 7);
      result(u.paths, {'exitCode': 0});
      await u.readLastResult();
      expect(u.stage.value, UpdateStage.updated);
      expect(u.updatedTo.value, '1.0.7');
      expect(u.pillVisible, isTrue);
      expect(File(u.paths.result).existsSync(), isFalse);
      expect(File(u.paths.job).existsSync(), isFalse);
      now = now.add(const Duration(days: 3));
      final later = make(installedBuild: 7);
      await later.readLastResult();
      expect(later.updatedTo.value, '1.0.7');
      now = now.add(const Duration(days: 5));
      final gone = make(installedBuild: 7);
      await gone.readLastResult();
      expect(gone.updatedTo.value, isNull);
      expect(UpdateService.notesUrl('1.0.7').toString(), 'https://showroompulse.web.app/releases/detail/?version=1.0.7');
    });

    test('UAC declined: Install cancelled, still on the old version', () async {
      final u = make();
      result(u.paths, {'cancelled': true});
      await u.readLastResult();
      expect(u.stage.value, UpdateStage.failed);
      expect(u.message.value, 'Install was cancelled. You are still on 1.0.6.');
    });

    test('setup exit codes: 5 is a cancel; 3 fails with the code and the log path', () async {
      final u = make();
      result(u.paths, {'exitCode': 5});
      await u.readLastResult();
      expect(u.message.value, startsWith('Install was cancelled'));
      final v = make();
      result(v.paths, {'exitCode': 3});
      await v.readLastResult();
      expect(v.message.value, contains('code 3'));
      expect(v.message.value, contains(v.paths.log));
      final w = make();
      result(w.paths, {'exitCode': 0});
      await w.readLastResult();
      expect(w.stage.value, UpdateStage.failed, reason: 'exit 0 but still build 6: not updated');
    });
  });

  test('UpdateResult reads PowerShell output and ignores garbage', () {
    expect(UpdateResult.parse('﻿{"version":"1.0.7","build":7,"exitCode":0}')!.outcome(7), UpdateOutcome.updated);
    expect(UpdateResult.parse('not json'), isNull);
  });
}
// Authored by: Moazzam Samoo
