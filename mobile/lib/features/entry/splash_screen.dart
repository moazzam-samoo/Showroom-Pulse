import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';
import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/utils/sp_motion.dart';
import '../../core/widgets/sp_debug_sheet.dart';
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

  void _completeCheck() {
    if (!mounted) return;
    final controller = AppStateScope.read(context);
    final nav = Navigator.of(context);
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

  Future<void> _openDebugSheet() async {
    _timer?.cancel();
    await SpDebugSheet.show(context);
    if (!mounted) return;
    _scheduleCheck();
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
              Align(
                alignment: Alignment.topRight,
                child: kDebugMode
                    ? IconButton(
                        tooltip: 'Preview Scenarios',
                        onPressed: _openDebugSheet,
                        icon: const Icon(
                          Icons.tune_rounded,
                          color: SpColors.textSecondary,
                        ),
                      )
                    : const SizedBox(height: SpTokens.minTouchTarget),
              ),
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
                                  'Could not verify showroom access in this preview. Check your scenario or try again.',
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
                  const Text(
                    'Android · R1',
                    style: SpTypography.labelSm,
                  ),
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
