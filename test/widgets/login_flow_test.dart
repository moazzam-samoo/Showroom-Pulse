import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:tahir_showroom/app/core/constants/app_assets.dart';
import 'package:tahir_showroom/app/core/services/walkthrough_service.dart';
import 'package:tahir_showroom/app/core/theme/app_theme.dart';
import 'package:tahir_showroom/app/features/auth/data/auth_service.dart';
import 'package:tahir_showroom/app/features/auth/presentation/controllers/login_controller.dart';
import 'package:tahir_showroom/app/features/auth/presentation/views/login_view.dart';
import 'package:tahir_showroom/app/features/settings/data/repositories/settings_repository.dart';
import 'package:tahir_showroom/app/features/settings/presentation/controllers/settings_controller.dart';

import '../helpers/test_env.dart';

void main() {
  late TestEnv env;

  Future<void> pumpLogin(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.runAsync(() async {
      env = await TestEnv.create();
      final auth = await AuthService().init();
      Get.put(auth);
      Get.put(await WalkthroughService().init());
      // registered at startup in the real app (logo, theme)
      Get.put(SettingsController(SettingsRepository(env.isarService)), permanent: true);
      await auth.createUser(username: 'admin', password: 'pw123', displayName: 'Admin');
      await Get.find<WalkthroughService>().markWalkthroughComplete();
    });
    Get.lazyPut(() => LoginController());

    await tester.pumpWidget(GetMaterialApp(
      theme: AppTheme.lightTheme,
      initialRoute: '/login',
      getPages: [
        GetPage(name: '/login', page: () => const LoginView()),
        GetPage(name: '/dashboard', page: () => const Scaffold(body: Text('DASHBOARD'))),
      ],
    ));
    await tester.pumpAndSettle();
  }

  tearDown(() async => env.dispose());

  Future<void> submit(WidgetTester tester, String user, String pass) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), user);
    await tester.enterText(fields.at(1), pass);
    final c = Get.find<LoginController>();
    await tester.runAsync(c.login);
    await tester.pumpAndSettle();
  }

  testWidgets('wrong password shows the generic error and stays on login', (tester) async {
    await pumpLogin(tester);
    await submit(tester, 'admin', 'nope');
    expect(Get.find<LoginController>().errorMessage.value, AuthService.invalidCredentialsMessage);
    expect(find.text('DASHBOARD'), findsNothing);
  });

  testWidgets('right password opens the dashboard', (tester) async {
    await pumpLogin(tester);
    await submit(tester, 'admin', 'pw123');
    expect(find.text('DASHBOARD'), findsOneWidget);
    expect(Get.find<AuthService>().isLoggedIn, isTrue);
  });

  testWidgets('login screen displays full-bleed background image', (tester) async {
    await pumpLogin(tester);
    final images = tester.widgetList<Image>(find.byType(Image)).where((img) {
      final provider = img.image;
      return provider is AssetImage && provider.assetName == AppAssets.loginBackground;
    }).toList();
    expect(images, hasLength(1));
    expect(images.single.fit, BoxFit.cover);
  });
}
// Authored by: Moazzam Samoo
