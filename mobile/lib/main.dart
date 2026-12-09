import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:showroom_firestore/showroom_firestore.dart';

import 'app.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'data/android_emi_notifications.dart';
import 'data/app_clock.dart';
import 'data/cloud/cloud_session.dart';
import 'data/cloud/cloud_workspace_source.dart';
import 'data/cloud/pairing_client.dart';
import 'data/cloud/record_cache.dart';
import 'data/emi_reminders.dart';
import 'data/pin_store.dart';
import 'data/phone_id.dart';
import 'data/session_store.dart';
import 'features/entry/qr_scanner.dart';
import 'firebase_options.dart';
import 'state/mock_app_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ready = await FirebaseBootstrap.run(
    () => Firebase.initializeApp(options: DefaultFirebaseOptions.android),
  );
  final sessions = await SessionStore.open();
  final support = await getApplicationSupportDirectory();
  final cache = RecordCache(File('${support.path}/records.bin'), SecureCacheKeyStore());
  final temporary = await getTemporaryDirectory();
  final pdfDir = Directory('${temporary.path}/pdfs');
  final clock = SystemClock();
  final projectId = DefaultFirebaseOptions.android.projectId;

  PairingClient pairing = const UnavailablePairingClient();
  CloudSession? login;
  FirestoreDocs? docs;
  if (ready) {
    login = CloudSession();
    final client = IdTokenClient(http.Client(), token: login.idToken);
    docs = FirestoreDocs(client, projectId: projectId, onServerDate: clock.serverDate);
    pairing = FirestorePairingClient(docs, login: login, phoneId: PhoneId.read);
  }

  final controller = MockAppController(
    firebaseReady: ready,
    useOwnerFixtures: false,
    clock: clock,
    pairing: pairing,
    sessions: sessions,
    pin: PinStore(SecureSecretStore()),
    deviceModel: () async => (await DeviceInfoPlugin().androidInfo).model,
    qrScanner: const CameraQrScanner(),
    ownerSourceFor: (login == null || docs == null)
        ? null
        : (s) => CloudWorkspaceSource(
              workspace: s.ws,
              uid: login!.uid ?? '',
              store: FirestoreSyncStore(IdTokenClient(http.Client(), token: login.idToken),
                  projectId: projectId),
              readDoc: (path) async => (await docs!.get(path))?.data,
              cache: cache,
              clock: clock,
            ),
    deleteLogin: login?.deleteLogin,
    signOutLogin: login?.signOut,
    clearCache: cache.clear,
    pdfDir: pdfDir,
    sharedPdfDir: Directory('${temporary.path}/share_plus'),
    reminders: EmiReminders(AndroidEmiNotifications()),
  );
  runApp(ShowroomPulseApp(controller: controller, firebaseReady: ready));
}
// Authored by: Moazzam Samoo
