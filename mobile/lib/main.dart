import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ready = await FirebaseBootstrap.run(
    () => Firebase.initializeApp(options: DefaultFirebaseOptions.android),
  );
  runApp(ShowroomPulseApp(firebaseReady: ready));
}
// Authored by: Moazzam Samoo
