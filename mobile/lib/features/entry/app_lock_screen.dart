import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_pin_keypad.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key, this.onUnlocked});

  final VoidCallback? onUnlocked;

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _entered = '';
  String? _inlineError;
  bool _checking = false;

  void _completeUnlock() {
    if (widget.onUnlocked != null) {
      widget.onUnlocked!();
      return;
    }
    final route = AppStateScope.read(context).ownerHomeRoute;
    Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
  }

  Future<void> _onDigit(String digit, MockAppController controller) async {
    if (_entered.length >= 4 || _checking || controller.pinWaiting) return;
    final next = '$_entered$digit';
    if (next.length < 4) {
      setState(() {
        _entered = next;
        _inlineError = null;
      });
      return;
    }

    setState(() => _entered = next);
    _checking = true;
    final ok = await controller.unlockWithPin(next);
    _checking = false;
    if (!mounted) return;
    if (ok) {
      setState(() {
        _entered = '';
        _inlineError = null;
      });
      _completeUnlock();
    } else {
      setState(() {
        _entered = '';
        // The wait's countdown comes live from the controller (build).
        _inlineError = controller.pinWaiting ? null : controller.pinError ?? 'Incorrect PIN. Try again.';
      });
    }
  }

  void _onBackspace() {
    if (_entered.isEmpty) return;
    setState(() {
      _entered = _entered.substring(0, _entered.length - 1);
      _inlineError = null;
    });
  }

  void _onBiometric(MockAppController controller) {
    controller.unlockWithBiometrics();
    if (!controller.isLocked) {
      setState(() {
        _entered = '';
        _inlineError = null;
      });
      _completeUnlock();
    }
  }

  Future<void> _forgotPin(MockAppController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forgot PIN?'),
        content: const Text(
          'This phone will be removed from your showroom. Pair it again from the PC.',
        ),
        actions: [
          SpTextAction(
            label: 'Cancel',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          SpPrimaryButton(
            label: 'Remove and pair again',
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // The wipe closes this screen and opens Welcome.
    await controller.forgotPin();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    // While the 5-try wait runs, the controller's countdown is shown live.
    final error = controller.pinWaiting ? controller.pinError : _inlineError;
    final ws = controller.currentWorkspace;
    final saved = controller.savedSession;
    final headerShowroom = controller.isDemo
        ? 'Sample Motors · Saddar'
        : saved != null
            ? '${saved.showroom} · Main branch'
            : '${ws.showroomName} · ${ws.branchName}';

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: SpColors.surfaceCanvas,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpTokens.space16,
                  vertical: SpTokens.space12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        headerShowroom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SpTypography.bodyStrong.copyWith(
                          color: SpColors.textSecondary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.lock_outline_rounded,
                      color: SpColors.navy,
                      size: 22,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SpTokens.space24,
                        vertical: SpTokens.space16,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: (constraints.maxHeight - 32).clamp(0, 1200),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text(
                              'Unlock Showroom Pulse',
                              textAlign: TextAlign.center,
                              style: SpTypography.headlineLg,
                            ),
                            const SizedBox(height: SpTokens.space8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 300),
                              child: Text(
                                'Business records stay hidden until you enter your 4-digit PIN.',
                                textAlign: TextAlign.center,
                                style: SpTypography.bodyMd.copyWith(
                                  color: SpColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: SpTokens.space24),
                            Semantics(
                              label: '${_entered.length} of 4 digits entered',
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (var i = 0; i < 4; i++) ...[
                                    if (i > 0)
                                      const SizedBox(width: SpTokens.space16),
                                    _PinDot(
                                      filled: i < _entered.length,
                                      error: error != null,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: SpTokens.space16),
                            if (error != null) ...[
                              Text(
                                error,
                                textAlign: TextAlign.center,
                                style: SpTypography.bodyStrong.copyWith(
                                  color: SpColors.errorText,
                                ),
                              ),
                              const SizedBox(height: SpTokens.space16),
                            ] else
                              const SizedBox(height: SpTokens.space16),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 320),
                              child: SpPinKeypad(
                                showBiometric: controller.biometricsEnabled,
                                onDigit: (d) => _onDigit(d, controller),
                                onBackspace: _onBackspace,
                                onBiometric: controller.biometricsEnabled
                                    ? () => _onBiometric(controller)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: SpTokens.space16),
                child: SpTextAction(
                  label: 'Forgot PIN? Pair this phone again',
                  underlined: true,
                  onPressed: () => _forgotPin(controller),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinDot extends StatelessWidget {
  const _PinDot({required this.filled, required this.error});

  final bool filled;
  final bool error;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: filled ? SpColors.navy : SpColors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: error
              ? SpColors.errorText
              : filled
                  ? SpColors.navy
                  : SpColors.borderControl,
          width: 1.5,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
