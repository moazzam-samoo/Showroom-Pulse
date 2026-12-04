import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Spike S3, Q7: does Firebase Auth work in a Windows Flutter build?
/// The real check is integration_test/auth_test.dart.

/// The Windows options of the main app (lib/firebase_options.dart).
const windowsOptions = FirebaseOptions(
  apiKey: 'AIzaSyCVQSo71mXHQJEp95ih-3D23veWKGAmb6c',
  appId: '1:653362909641:web:8dc33f1e8ae868ec419818',
  messagingSenderId: '653362909641',
  projectId: 'showroom-management-syst-6a941',
  authDomain: 'showroom-management-syst-6a941.firebaseapp.com',
  storageBucket: 'showroom-management-syst-6a941.firebasestorage.app',
);

Future<void> initFirebase() async {
  if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: windowsOptions);
}

/// The claims inside a Firebase ID token. On Windows,
/// `IdTokenResult.claims` is always null, so the app reads the token itself
/// (for display only; the security rules check the token on the server).
Map<String, dynamic> tokenClaims(String idToken) {
  final parts = idToken.split('.');
  if (parts.length != 3) throw const FormatException('Not a JWT');
  return jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1])))) as Map<String, dynamic>;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initFirebase();
  runApp(MaterialApp(
    home: Scaffold(
      body: Center(
        child: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (_, s) => Text(s.data == null ? 'Signed out' : 'Signed in: ${s.data!.email}'),
        ),
      ),
    ),
  ));
}
// Authored by: Moazzam Samoo
