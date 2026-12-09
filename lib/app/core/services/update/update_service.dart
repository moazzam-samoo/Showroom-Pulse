import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';

import '../../app_version.dart';
import 'update_feed.dart';
import 'update_installer.dart';

/// One state for the Dashboard pill and Settings → Updates (plan §5, §12.8).
enum UpdateStage {
  /// Not checked yet.
  idle,
  checking,
  upToDate,

  /// The feed could not be read; daily work is not affected.
  offline,
  available,
  downloading,

  /// SHA-256 and signature check of the downloaded setup.
  verifying,

  /// Downloaded and verified: **Restart to update**.
  ready,

  /// The pre-update backup, then the app closes.
  backingUp,
  updated,
  failed,
}

/// The release on offer: its verified manifest and notes.
class UpdateOffer {
  const UpdateOffer(this.manifest, this.release);
  final UpdateManifest manifest;
  final ReleaseInfo release;

  String get version => manifest.version;
  int get build => manifest.build;
  String get sizeText => '${(manifest.sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Checks for a new Windows release, downloads and verifies it, makes the
/// pre-update backup and hands the install to the PowerShell wrapper (§12.1).
/// Every outside effect is a seam, so the whole flow is tested.
class UpdateService extends GetxService {
  UpdateService({
    ReleaseFeed? feed,
    http.Client Function()? client,
    UpdatePaths? paths,
    this.publicKey = updatePublicKey,
    this.installedVersion = AppVersionInfo.version,
    this.installedBuild = AppVersionInfo.build,
    required this.backup,
    Future<bool> Function()? closeDatabase,
    Future<void> Function(String executable, List<String> arguments)? launch,
    Future<void> Function()? exitApp,
    String? Function()? busyReason,
    DateTime Function()? clock,
  })  : _feed = feed ?? FirestoreReleaseFeed(),
        _client = client ?? http.Client.new,
        paths = paths ?? UpdatePaths.forUser(),
        _closeDatabase = closeDatabase ?? (() async => true),
        _launch = launch ?? _startDetached,
        _exitApp = exitApp ?? (() async => exit(0)),
        _busyReason = busyReason ?? (() => null),
        _clock = clock ?? DateTime.now;

  final ReleaseFeed _feed;
  final http.Client Function() _client;
  final UpdatePaths paths;
  final String publicKey;
  final String installedVersion;
  final int installedBuild;

  /// Makes and checks the `before_update_<version>` checkpoint; throws on failure.
  final Future<void> Function(String version) backup;
  final Future<bool> Function() _closeDatabase;
  final Future<void> Function(String, List<String>) _launch;
  final Future<void> Function() _exitApp;

  /// Why the app cannot close now (a sale or backup running), or null.
  final String? Function() _busyReason;
  final DateTime Function() _clock;

  static const checkEvery = Duration(hours: 6);
  static const showUpdatedFor = Duration(days: 7);
  static const dismissedKey = 'update_dismissed_build';
  static const doneVersionKey = 'update_done_version';
  static const doneAtKey = 'update_done_at_ms';
  static const releasesPage = 'https://showroompulse.web.app/releases/';

  final stage = UpdateStage.idle.obs;
  final offer = Rxn<UpdateOffer>();

  /// 0..1 while downloading.
  final progress = 0.0.obs;

  /// The error of the failed step, or a note.
  final message = ''.obs;
  final lastChecked = Rxn<DateTime>();

  /// Set after a successful update (shown for 7 days).
  final updatedTo = RxnString();

  /// The pill was hidden for this build (✕).
  final dismissedBuild = 0.obs;

  /// The step to retry from after a failure.
  UpdateStage _failedAt = UpdateStage.available;
  bool _cancel = false;
  Timer? _timer;

  /// Set at the first line of [download] / [restartToUpdate], before any
  /// await: a double click must not start a second download or install.
  bool _downloading = false;
  bool _restarting = false;

  /// Whether the Dashboard pill shows.
  bool get pillVisible => switch (stage.value) {
        UpdateStage.available => offer.value != null && !(offer.value!.build == dismissedBuild.value && !mustUpdate),
        UpdateStage.downloading || UpdateStage.verifying || UpdateStage.ready || UpdateStage.backingUp => true,
        UpdateStage.updated => updatedTo.value != null,
        UpdateStage.failed => offer.value != null,
        _ => false,
      };

  /// This build is older than the release's minimum: no ✕.
  bool get mustUpdate => (offer.value?.manifest.minSupportedBuild ?? 0) > installedBuild;

  /// `https://showroompulse.web.app/releases/detail/?version=1.0.7`
  static Uri notesUrl(String version) =>
      Uri.parse('${releasesPage}detail/?version=${Uri.encodeQueryComponent(version)}');

  /// At start: the result of the last install, then a check, then every 6 hours.
  Future<void> start() async {
    await readLastResult();
    unawaited(check());
    _timer?.cancel();
    _timer = Timer.periodic(checkEvery, (_) => check());
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  /// Asks the feed for the current release. A busy flow (download, ready)
  /// is never interrupted by a background check.
  Future<void> check({bool manual = false}) async {
    const busy = {UpdateStage.checking, UpdateStage.downloading, UpdateStage.verifying, UpdateStage.ready, UpdateStage.backingUp};
    if (busy.contains(stage.value)) return;
    final keepUpdated = stage.value == UpdateStage.updated;
    final before = stage.value;
    stage.value = UpdateStage.checking;
    try {
      final prefs = await SharedPreferences.getInstance();
      dismissedBuild.value = prefs.getInt(dismissedKey) ?? 0;
      final release = await _feed.latest();
      lastChecked.value = _clock();
      final manifest = release?.verified(publicKey: publicKey);
      if (release == null || manifest == null || manifest.build <= installedBuild) {
        offer.value = null;
        stage.value = keepUpdated ? UpdateStage.updated : UpdateStage.upToDate;
        message.value = '';
        return;
      }
      offer.value = UpdateOffer(manifest, release);
      message.value = '';
      stage.value = await _alreadyDownloaded(manifest) ? UpdateStage.ready : UpdateStage.available;
    } on LicenseException catch (e) {
      // A record the update key did not sign: never offered.
      offer.value = null;
      message.value = e.message;
      stage.value = keepUpdated ? UpdateStage.updated : UpdateStage.upToDate;
      debugPrint('UpdateService: release refused - ${e.message}');
    } catch (e) {
      lastChecked.value = _clock();
      message.value = 'Could not check for updates. The app works as usual; it tries again later.';
      stage.value = manual || before == UpdateStage.idle || before == UpdateStage.offline
          ? UpdateStage.offline
          : (keepUpdated ? UpdateStage.updated : before);
    }
  }

  /// ✕ on the pill: hidden until a newer build is published.
  Future<void> dismiss() async {
    final o = offer.value;
    if (o == null || mustUpdate) return;
    dismissedBuild.value = o.build;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(dismissedKey, o.build);
  }

  /// "See what's new" or ✕ after an update.
  Future<void> dismissUpdated() async {
    updatedTo.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(doneVersionKey);
    await prefs.remove(doneAtKey);
    stage.value = offer.value == null ? UpdateStage.upToDate : UpdateStage.available;
  }

  /// **Download & install**: download, verify, then Ready.
  Future<void> download() async {
    final o = offer.value;
    if (o == null || _downloading) return;
    if (stage.value == UpdateStage.downloading || stage.value == UpdateStage.verifying) return;
    _downloading = true;
    final m = o.manifest;
    _cancel = false;
    message.value = '';
    progress.value = 0;
    try {
      await Directory(paths.dir).create(recursive: true);
      if (!await _alreadyDownloaded(m)) {
        stage.value = UpdateStage.downloading;
        await _fetch(m);
        if (_cancel) return;
        stage.value = UpdateStage.verifying;
        final part = File(paths.partial);
        if (await _sha256(part) != m.sha256) {
          await part.delete();
          throw const _UpdateError('The download did not match the published file. Try again.');
        }
        final target = File(paths.setup(m.version));
        if (await target.exists()) await target.delete();
        await part.rename(target.path);
      }
      stage.value = UpdateStage.ready;
    } on _UpdateError catch (e) {
      _fail(UpdateStage.available, e.message);
    } catch (e) {
      if (_cancel) return;
      _fail(UpdateStage.available, 'The download stopped. Check the internet and try again.');
      debugPrint('UpdateService: download failed - $e');
    } finally {
      _downloading = false;
    }
  }

  void cancelDownload() {
    if (stage.value != UpdateStage.downloading) return;
    _cancel = true;
    stage.value = UpdateStage.available;
    progress.value = 0;
    final part = File(paths.partial);
    if (part.existsSync()) {
      try {
        part.deleteSync();
      } catch (_) {}
    }
  }

  /// Why **Restart to update** is disabled now, or null.
  String? get blockedReason => _busyReason();

  /// **Restart to update**: backup, write the job, close the database, start
  /// the wrapper and exit. Any failure before the exit keeps the app open.
  Future<void> restartToUpdate() async {
    final o = offer.value;
    if (o == null || stage.value != UpdateStage.ready || _restarting) return;
    final busy = _busyReason();
    if (busy != null) {
      message.value = busy;
      return;
    }
    _restarting = true;
    stage.value = UpdateStage.backingUp;
    final m = o.manifest;
    final setup = File(paths.setup(m.version));
    try {
      if (!await setup.exists() || await _sha256(setup) != m.sha256) {
        throw const _UpdateError('The downloaded setup is missing or changed. Download it again.');
      }
      try {
        await backup(m.version);
      } catch (e) {
        throw _UpdateError('The backup before the update failed, so nothing was installed. ($e)');
      }
      final job = UpdateJob(
        version: m.version,
        build: m.build,
        setupPath: setup.path,
        sha256: m.sha256,
        appExe: Platform.resolvedExecutable,
        pid: pid,
        logPath: paths.log,
      );
      final result = File(paths.result);
      if (await result.exists()) await result.delete();
      await File(paths.job).writeAsString(jsonEncode(job.toJson()));
      await File(paths.script).writeAsString(wrapperScript(paths));
      if (!await _closeDatabase()) {
        throw const _UpdateError('The database could not be closed. Close the app, open it again and retry.');
      }
      final cmd = wrapperCommand(paths.script);
      await _launch(cmd.executable, cmd.arguments);
      await _exitApp();
    } on _UpdateError catch (e) {
      _fail(UpdateStage.ready, e.message);
    } catch (e) {
      _fail(UpdateStage.ready, 'The update could not start: $e');
    } finally {
      _restarting = false;
    }
  }

  /// **Try again**: from the step that failed.
  Future<void> retry() async {
    if (stage.value != UpdateStage.failed) return;
    if (_failedAt == UpdateStage.ready) {
      stage.value = UpdateStage.ready;
      await restartToUpdate();
    } else {
      stage.value = UpdateStage.available;
      await download();
    }
  }

  /// Once per start: what the wrapper wrote (WU07 Updated / WU08 failed or
  /// cancelled). The job files are removed, the log is kept.
  Future<void> readLastResult() async {
    final prefs = await SharedPreferences.getInstance();
    final file = File(paths.result);
    if (await file.exists()) {
      final r = UpdateResult.parse(await file.readAsString());
      for (final f in [paths.result, paths.job, paths.script]) {
        try {
          final x = File(f);
          if (await x.exists()) await x.delete();
        } catch (_) {}
      }
      if (r != null) {
        switch (r.outcome(installedBuild)) {
          case UpdateOutcome.updated:
            await prefs.setString(doneVersionKey, installedVersion);
            await prefs.setInt(doneAtKey, _clock().millisecondsSinceEpoch);
            try {
              final s = File(paths.setup(r.version));
              if (await s.exists()) await s.delete();
            } catch (_) {}
          case UpdateOutcome.cancelled:
            _failedAt = UpdateStage.ready;
            message.value = 'Install was cancelled. You are still on $installedVersion.';
            stage.value = UpdateStage.failed;
            return;
          case UpdateOutcome.failed:
            _failedAt = UpdateStage.ready;
            message.value = '${r.failureText(installedBuild)} Log: ${paths.log}';
            stage.value = UpdateStage.failed;
            return;
        }
      }
    }
    final done = prefs.getString(doneVersionKey);
    final at = prefs.getInt(doneAtKey);
    if (done != null && at != null && _clock().difference(DateTime.fromMillisecondsSinceEpoch(at)) < showUpdatedFor) {
      updatedTo.value = done;
      stage.value = UpdateStage.updated;
    }
  }

  void _fail(UpdateStage at, String why) {
    _failedAt = at;
    message.value = why;
    stage.value = UpdateStage.failed;
  }

  Future<bool> _alreadyDownloaded(UpdateManifest m) async {
    final f = File(paths.setup(m.version));
    return await f.exists() && await f.length() == m.sizeBytes && await _sha256(f) == m.sha256;
  }

  Future<void> _fetch(UpdateManifest m) async {
    final client = _client();
    IOSink? sink;
    try {
      final res = await client.send(http.Request('GET', Uri.parse(m.url))).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw _UpdateError('The download server answered ${res.statusCode}. Try again later.');
      final declared = res.contentLength;
      if (declared != null && declared != m.sizeBytes) {
        throw const _UpdateError('The download has a different size than the published file.');
      }
      sink = File(paths.partial).openWrite();
      var got = 0;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
        if (_cancel) break;
        got += chunk.length;
        if (got > m.sizeBytes) throw const _UpdateError('The download is larger than the published file.');
        sink.add(chunk);
        progress.value = got / m.sizeBytes;
      }
      await sink.close();
      sink = null;
      if (!_cancel && got != m.sizeBytes) throw const _UpdateError('The download stopped before the end. Try again.');
    } finally {
      await sink?.close();
      client.close();
    }
  }

  static Future<String> _sha256(File f) async => (await sha256.bind(f.openRead()).first).toString();

  static Future<void> _startDetached(String executable, List<String> arguments) async {
    await Process.start(executable, arguments, mode: ProcessStartMode.detached);
  }
}

class _UpdateError implements Exception {
  const _UpdateError(this.message);
  final String message;
}

// Authored by: Moazzam Samoo
