import 'package:flutter/material.dart';

import 'core/navigation/sp_routes.dart';
import 'core/theme/sp_theme.dart';
import 'core/utils/sp_motion.dart';
import 'core/widgets/sp_bottom_nav_shell.dart';
import 'features/entry/app_lock_screen.dart';
import 'features/entry/app_lock_setup_screen.dart';
import 'features/entry/choose_workspace_screen.dart';
import 'features/entry/device_access_screen.dart';
import 'features/entry/pairing_code_screen.dart';
import 'features/entry/password_recovery_screen.dart';
import 'features/entry/sign_in_screen.dart';
import 'features/entry/splash_screen.dart';
import 'features/entry/welcome_screen.dart';
import 'features/home/owner_home_screen.dart';
import 'features/more/more_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/settings/account_privacy_screen.dart';
import 'state/app_scenarios.dart';
import 'state/app_state_scope.dart';
import 'state/mock_app_controller.dart';

class ShowroomPulseApp extends StatefulWidget {
  const ShowroomPulseApp({
    super.key,
    this.controller,
    this.initialRoute = SpRoutes.splash,
    this.splashDelay = const Duration(milliseconds: 900),
    this.firebaseReady = true,
  });

  final MockAppController? controller;

  /// Whether Firebase started (see `FirebaseBootstrap`); used when the app
  /// makes its own controller.
  final bool firebaseReady;
  final String initialRoute;
  final Duration splashDelay;

  @override
  State<ShowroomPulseApp> createState() => _ShowroomPulseAppState();
}

class _ShowroomPulseAppState extends State<ShowroomPulseApp>
    with WidgetsBindingObserver {
  late final MockAppController _controller =
      widget.controller ?? MockAppController(firebaseReady: widget.firebaseReady);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.handleAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      controller: _controller,
      child: MaterialApp(
        title: 'Showroom Pulse',
        debugShowCheckedModeBanner: false,
        theme: SpTheme.light(),
        initialRoute: widget.initialRoute,
        onGenerateRoute: (settings) {
          final WidgetBuilder? screen = switch (settings.name) {
            SpRoutes.splash => (_) =>
                SplashScreen(checkDelay: widget.splashDelay),
            SpRoutes.welcome => (_) => const WelcomeScreen(),
            SpRoutes.shell => (_) => const _WorkspaceShell(),
            SpRoutes.signIn => (_) => const SignInScreen(),
            SpRoutes.recovery => (_) => PasswordRecoveryScreen(
                  initialEmail: settings.arguments as String?,
                ),
            SpRoutes.pairing => (_) => const PairingCodeScreen(),
            SpRoutes.workspace => (_) => const ChooseWorkspaceScreen(),
            SpRoutes.appLock => (_) => const AppLockScreen(),
            SpRoutes.appLockSetup => (_) => AppLockSetupScreen(
                  isFromSettings: settings.arguments == true,
                ),
            SpRoutes.deviceAccess => (_) => const DeviceAccessScreen(),
            SpRoutes.privacyPublic => (_) =>
                const AccountPrivacyScreen(publicOnly: true),
            _ => null,
          };
          if (screen == null) return null;

          final transition = switch (settings.name) {
            SpRoutes.splash || SpRoutes.welcome => SpMotion.reveal,
            SpRoutes.appLockSetup => SpMotion.step,
            _ => SpMotion.push,
          };
          return SpMotion.route<void>(
            context,
            builder: screen,
            duration: transition,
            settings: settings,
          );
        },
        onUnknownRoute: (settings) => SpMotion.route<void>(
          context,
          builder: (_) => const WelcomeScreen(),
          settings: settings,
        ),
      ),
    );
  }
}

class _WorkspaceShell extends StatelessWidget {
  const _WorkspaceShell();

  void _handleExitDemo(BuildContext context, MockAppController controller) {
    controller.exitDemo();
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      SpRoutes.welcome,
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    if (!controller.isDemo &&
        controller.pairingStatus == PairingStatus.revoked) {
      return const DeviceAccessScreen();
    }
    if (controller.isOwner && controller.isLocked) {
      return AppLockScreen(onUnlocked: () {});
    }
    return SpBottomNavShell(
      onExitDemo: () => _handleExitDemo(context, controller),
      homeBuilder: (_) => const OwnerHomeScreen(),
      reportsBuilder: (_) => const ReportsScreen(),
      moreBuilder: (_) => MoreScreen(
        onExitDemo: () => _handleExitDemo(context, controller),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
