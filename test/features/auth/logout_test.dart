import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/widgets/sidebar_navigation.dart';
import 'package:tahir_showroom/app/features/auth/data/auth_service.dart';

import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  testWidgets('logout ends the saved "keep me logged in" session', (tester) async {
    late AuthService auth;
    await tester.runAsync(() async {
      env = await TestEnv.create();
      auth = await AuthService().init();
      Get.put(auth);
      await auth.createUser(username: 'admin', password: 'pw', displayName: 'A');
      await auth.login(username: 'admin', password: 'pw', keepLoggedIn: true);
    });
    await tester.pumpWidget(GetMaterialApp(
      initialRoute: '/home',
      getPages: [
        GetPage(name: '/home', page: () => const Scaffold(body: Text('HOME'))),
        GetPage(name: '/login', page: () => const Scaffold(body: Text('LOGIN'))),
      ],
    ));

    await tester.runAsync(performLogout);
    await tester.pumpAndSettle();

    expect(find.text('LOGIN'), findsOneWidget);
    expect(auth.isLoggedIn, isFalse);
    final restored = await tester.runAsync(() async => (await AuthService().init()).checkSavedSession());
    expect(restored, isFalse);
    await tester.runAsync(env.dispose);
  });
}
