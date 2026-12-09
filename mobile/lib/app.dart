import 'package:flutter/material.dart';

import 'core/navigation/sp_routes.dart';
import 'core/theme/sp_theme.dart';
import 'core/utils/sp_motion.dart';
import 'core/widgets/sp_bottom_nav_shell.dart';
import 'data/local_wipe.dart';
import 'features/about/about_us_screen.dart';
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

  final _navigator = GlobalKey<NavigatorState>();
  late final List<Future<void> Function(WipeEnd)> _wipeSteps = [
    // (2) close every open route above the first one
    (end) async => _navigator.currentState?.popUntil((r) => r.isFirst),
    // (3) delete the local data (a closure of its own: a method tear-off
    // equals the next app's, and dispose would remove that one too)
    (end) => _controller.wipeData(end),
    // (4) the end screen (not awaited: the route's future ends only when it closes)
    (end) async {
      _navigator.currentState?.pushNamedAndRemoveUntil(_controller.endRouteFor(end), (_) => false);
    },
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The app opens in the foreground: the auto refresh runs (it reads
    // nothing while locked or before a showroom is on the phone).
    _controller.autoRefresh.start();
    LocalWipe.steps
      ..clear()
      ..addAll(_wipeSteps);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.autoRefresh.stop();
    for (final step in _wipeSteps) {
      LocalWipe.steps.remove(step);
    }
    if (widget.controller == null) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.handleAppResumed();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _controller.handleAppPaused();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppStateScope(
      controller: _controller,
      child: MaterialApp(
        title: 'Showroom Pulse',
        navigatorKey: _navigator,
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
            SpRoutes.aboutUs => (_) => const AboutUsScreen(),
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
