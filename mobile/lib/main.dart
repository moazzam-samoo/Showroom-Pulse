import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:showroom_firestore/showroom_firestore.dart';

import 'app.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'data/cloud/cloud_session.dart';
import 'data/cloud/pairing_client.dart';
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
  final PairingClient pairing;
  if (ready) {
    final login = CloudSession();
    pairing = FirestorePairingClient(
      FirestoreDocs(
        IdTokenClient(http.Client(), token: login.idToken),
        projectId: DefaultFirebaseOptions.android.projectId,
      ),
      login: login,
    );
  } else {
    pairing = const UnavailablePairingClient();
  }
  final controller = MockAppController(
    firebaseReady: ready,
    pairing: pairing,
    sessions: sessions,
    deviceModel: () async => (await DeviceInfoPlugin().androidInfo).model,
    qrScanner: const CameraQrScanner(),
  );
  runApp(ShowroomPulseApp(controller: controller, firebaseReady: ready));
}
// Authored by: Moazzam Samoo
