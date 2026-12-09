import 'dart:async';

import 'package:flutter/material.dart';

import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';
import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_motion.dart';
import '../../core/widgets/sp_logo.dart';
import '../../core/widgets/sp_state_view.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    this.checkDelay = const Duration(milliseconds: 900),
  });

  final Duration checkDelay;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _timer;
  bool _hasError = false;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _revealed = true);
      _scheduleCheck();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _scheduleCheck() {
    _timer?.cancel();
    setState(() => _hasError = false);
    _timer = Timer(widget.checkDelay, _completeCheck);
  }

  Future<void> _completeCheck() async {
    if (!mounted) return;
    final controller = AppStateScope.read(context);
    final nav = Navigator.of(context);
    // A paired phone, or a pairing the app was closed during (plan Task 2).
    final String? resume;
    try {
      resume = await controller.resumeAtStart();
    } catch (_) {
      if (mounted) setState(() => _hasError = true);
      return;
    }
    if (!mounted) return;
    if (resume == MockAppController.alreadyRouted) return; // the wipe chose the screen
    if (resume != null) {
      nav.pushReplacementNamed(resume);
      return;
    }
    switch (controller.startupScenario) {
      case StartupScenario.firstLaunch:
        nav.pushReplacementNamed(SpRoutes.welcome);
      case StartupScenario.returningLocked:
        controller
          ..isPinConfigured = true
          ..startOwnerSession(requireLock: true);
        nav.pushReplacementNamed(SpRoutes.appLock);
      case StartupScenario.pendingDevice:
        controller.setPairingStatus(PairingStatus.waiting);
        nav.pushReplacementNamed(SpRoutes.deviceAccess);
      case StartupScenario.startupError:
        setState(() => _hasError = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fadeDuration = SpMotion.duration(context, SpMotion.reveal);

    return Scaffold(
      backgroundColor: SpColors.surfaceCanvas,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(SpTokens.space16),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: AnimatedOpacity(
                    opacity: _revealed ? 1 : 0,
                    duration: fadeDuration,
                    curve: SpMotion.standardOut,
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SpLogo(size: 88, clearSpace: SpTokens.space8),
                          const SizedBox(height: SpTokens.space12),
                          const Text(
                            'Showroom Pulse',
                            textAlign: TextAlign.center,
                            style: SpTypography.displayLg,
                          ),
                          const SizedBox(height: SpTokens.space8),
                          Text(
                            _hasError
                                ? 'Unable to verify access'
                                : 'Checking showroom access...',
                            textAlign: TextAlign.center,
                            style: SpTypography.bodyMd.copyWith(
                              color: SpColors.textSecondary,
                            ),
                          ),
                          if (_hasError) ...[
                            const SizedBox(height: SpTokens.space24),
                            SpStateView.error(
                              title: 'Startup check failed',
                              message:
                                  'Showroom access could not be checked. Please try again.',
                              onRetry: _scheduleCheck,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_hasError) ...[
                    Container(
                      width: 56,
                      height: 4,
                      decoration: BoxDecoration(
                        color: SpColors.borderSubtle,
                        borderRadius: BorderRadius.circular(SpTokens.radiusFull),
                      ),
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: 28,
                        height: 4,
                        decoration: BoxDecoration(
                          color: SpColors.cyan,
                          borderRadius:
                              BorderRadius.circular(SpTokens.radiusFull),
                        ),
                      ),
                    ),
                    const SizedBox(height: SpTokens.space12),
                  ],
                  const SizedBox(height: SpTokens.space8),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
