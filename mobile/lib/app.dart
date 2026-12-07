import 'package:flutter/material.dart';

import 'core/navigation/sp_routes.dart';
import 'core/theme/sp_theme.dart';
import 'core/utils/sp_motion.dart';
import 'core/widgets/sp_bottom_nav_shell.dart';
import 'features/entry/app_lock_screen.dart';
import 'features/entry/app_lock_setup_screen.dart';
import 'features/entry/choose_workspace_screen.dart';
import 'features/entry/coming_next_screen.dart';
import 'features/entry/device_access_screen.dart';
import 'features/entry/pairing_code_screen.dart';
import 'features/entry/password_recovery_screen.dart';
import 'features/entry/sign_in_screen.dart';
import 'features/entry/splash_screen.dart';
import 'features/entry/welcome_screen.dart';
import 'features/home/owner_home_screen.dart';
import 'features/more/more_screen.dart';
import 'features/reports/reports_screen.dart';
import 'state/app_scenarios.dart';
import 'state/app_state_scope.dart';
import 'state/mock_app_controller.dart';

class ShowroomPulseApp extends StatefulWidget {
  const ShowroomPulseApp({
    super.key,
    this.controller,
    this.initialRoute = SpRoutes.splash,
    this.splashDelay = const Duration(milliseconds: 900),
  });

  final MockAppController? controller;
  final String initialRoute;
  final Duration splashDelay;

  @override
  State<ShowroomPulseApp> createState() => _ShowroomPulseAppState();
}

class _ShowroomPulseAppState extends State<ShowroomPulseApp>
    with WidgetsBindingObserver {
  late final MockAppController _controller =
      widget.controller ?? MockAppController();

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
          switch (settings.name) {
            case SpRoutes.splash:
              return SpMotion.route<void>(
                context,
                duration: SpMotion.reveal,
                builder: (_) => SplashScreen(checkDelay: widget.splashDelay),
              );
            case SpRoutes.welcome:
              return SpMotion.route<void>(
                context,
                duration: SpMotion.reveal,
                builder: (_) => const WelcomeScreen(),
              );
            case SpRoutes.shell:
              return SpMotion.route<void>(
                context,
                builder: (_) => const FoundationShellHost(),
              );
            case SpRoutes.signIn:
              return SpMotion.route<void>(
                context,
                builder: (_) => const SignInScreen(),
              );
            case SpRoutes.recovery:
              return SpMotion.route<void>(
                context,
                builder: (_) => PasswordRecoveryScreen(
                  initialEmail: settings.arguments as String?,
                ),
              );
            case SpRoutes.pairing:
              return SpMotion.route<void>(
                context,
                builder: (_) => const PairingCodeScreen(),
              );
            case SpRoutes.workspace:
              return SpMotion.route<void>(
                context,
                builder: (_) => const ChooseWorkspaceScreen(),
              );
            case SpRoutes.appLock:
              return SpMotion.route<void>(
                context,
                builder: (_) => const AppLockScreen(),
              );
            case SpRoutes.appLockSetup:
              return SpMotion.route<void>(
                context,
                duration: SpMotion.step,
                builder: (_) => AppLockSetupScreen(
                  isFromSettings: settings.arguments == true,
                ),
              );
            case SpRoutes.deviceAccess:
              return SpMotion.route<void>(
                context,
                builder: (_) => const DeviceAccessScreen(),
              );
            case SpRoutes.privacyPublic:
              return SpMotion.route<void>(
                context,
                builder: (_) => const ComingNextScreen(
                  title: 'Account & Privacy',
                  subtitle: 'Public Policy Preview (16)',
                  description:
                      'Showroom Pulse R1 displays read-only branch snapshots synced from your showroom Windows PC. No customer documents or passwords are stored on this device in preview mode.',
                ),
              );
            default:
              return SpMotion.route<void>(
                context,
                builder: (_) => const WelcomeScreen(),
              );
          }
        },
      ),
    );
  }
}

/// Temporary F0 host showcasing the theme, logo, 3-tab shell, and reconciled fixtures
/// until individual screens 11–44 and P1 are wired in order.
class FoundationShellHost extends StatelessWidget {
  const FoundationShellHost({super.key});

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
