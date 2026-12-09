import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:showroom_license/showroom_license.dart';
import 'package:tahir_showroom/app/core/app_version.dart';
import 'package:tahir_showroom/app/core/license/license_links.dart';
import 'package:tahir_showroom/app/core/services/update/update_feed.dart';
import 'package:tahir_showroom/app/core/services/update/update_installer.dart';
import 'package:tahir_showroom/app/core/services/update/update_service.dart';
import 'package:tahir_showroom/app/core/widgets/update_pill.dart';
import 'package:tahir_showroom/app/features/settings/presentation/views/updates_settings_view.dart';

import '../../helpers/pump.dart';

class _Feed implements ReleaseFeed {
  ReleaseInfo? release;
  @override
  Future<ReleaseInfo?> latest() async => release;
}

/// The Dashboard pill and Settings → Updates follow one UpdateService state.
void main() {
  final keys = LicenseKeys.generate();
  final bytes = Uint8List.fromList(List.generate(1000, (i) => i % 7));
  late Directory dir;
  late _Feed feed;
  late UpdateService u;
  final opened = <Uri>[];

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('sp_update_ui_');
    feed = _Feed();
    final m = UpdateManifest(
      version: '9.9.9',
      build: AppVersionInfo.build + 1,
      url: 'https://example.com/s.exe',
      sizeBytes: bytes.length,
      sha256: sha256.convert(bytes).toString(),
      minSupportedBuild: 0,
    );
    feed.release = ReleaseInfo(
        id: 'r', manifestText: m.canonical(), signature: m.sign(keys.privateKey), whatsNew: const ['Faster reports']);
    u = UpdateService(
      feed: feed,
      paths: UpdatePaths('${dir.path}/u'),
      publicKey: keys.publicKey,
      backup: (_) async {},
    );
    Get.put(u);
    opened.clear();
    LicenseLinks.open = (uri) async => opened.add(uri);
  });
  tearDown(() {
    Get.reset();
    dir.deleteSync(recursive: true);
  });

  testWidgets('pill: hidden when up to date, shows an available update, ✕ hides it', (tester) async {
    await pumpWidgetInApp(tester, const UpdatePill());
    expect(find.byKey(const Key('updatePill')), findsNothing);
    await tester.runAsync(u.check);
    await tester.pump();
    expect(find.text('Update available · Download & install'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('updatePill.close')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(find.byKey(const Key('updatePill')), findsNothing);
  });

  testWidgets('pill states: ready, failed, updated (See what\'s new opens the notes)', (tester) async {
    await pumpWidgetInApp(tester, const UpdatePill());
    await tester.runAsync(u.check);
    u.stage.value = UpdateStage.ready;
    await tester.pump();
    expect(find.text('Restart to update'), findsOneWidget);
    u.message.value = 'Install was cancelled. You are still on 1.0.6.';
    u.stage.value = UpdateStage.failed;
    await tester.pump();
    expect(find.text('Install cancelled · Try again'), findsOneWidget);
    u.updatedTo.value = '1.0.7';
    u.stage.value = UpdateStage.updated;
    await tester.pump();
    expect(find.text("Updated to 1.0.7 · See what's new"), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('updatePill.label')));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    expect(opened.single.toString(), 'https://showroompulse.web.app/releases/detail/?version=1.0.7');
    expect(find.textContaining('Updated to'), findsNothing, reason: 'gone after the click');
    expect(find.text('Update available · Download & install'), findsOneWidget,
        reason: 'a still newer release (9.9.9 here) is offered next');
  });

  testWidgets('Settings → Updates: installed version, the offer with notes, Check for updates', (tester) async {
    await pumpWidgetInApp(tester, const SizedBox(height: 860, child: UpdatesSettingsView()));
    expect(find.text(AppVersionInfo.label), findsOneWidget);
    expect(find.text('Not checked yet.'), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('updates.check')));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();
    expect(find.textContaining('Version 9.9.9 is available'), findsOneWidget);
    expect(find.text('${AppVersionInfo.version} → 9.9.9'), findsOneWidget);
    expect(find.text('•  Faster reports'), findsOneWidget);
    expect(find.byKey(const Key('updates.download')), findsOneWidget);
    feed.release = null;
    await tester.runAsync(() => u.check(manual: true));
    await tester.pump();
    expect(find.text('You have the latest version.'), findsOneWidget);
  });
}
// Authored by: Moazzam Samoo
