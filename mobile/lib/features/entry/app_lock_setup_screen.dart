import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_pin_keypad.dart';
import '../../core/widgets/sp_status_badge.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class AppLockSetupScreen extends StatefulWidget {
  const AppLockSetupScreen({super.key, this.isFromSettings = false});

  final bool isFromSettings;

  @override
  State<AppLockSetupScreen> createState() => _AppLockSetupScreenState();
}

class _AppLockSetupScreenState extends State<AppLockSetupScreen> {
  String _firstPin = '';
  String _confirmPin = '';
  bool _isConfirmStep = false;
  late bool _showPinEditor = !widget.isFromSettings;
  bool _biometrics = true;
  bool _autoLock = true;
  bool _initialized = false;
  String? _errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final controller = AppStateScope.read(context);
      _biometrics = controller.biometricsEnabled;
      _autoLock = controller.autoLockEnabled;
      _initialized = true;
    }
  }

  String get _activePin => _isConfirmStep ? _confirmPin : _firstPin;

  bool get _isConfirmed =>
      _isConfirmStep &&
      _confirmPin.length == 4 &&
      _confirmPin == _firstPin &&
      _errorMessage == null;

  void _onDigit(String digit) {
    if (_isConfirmStep && _errorMessage != null) {
      setState(() {
        _errorMessage = null;
        _confirmPin = digit;
      });
      return;
    }
    if (_activePin.length >= 4) return;
    setState(() {
      _errorMessage = null;
      if (_isConfirmStep) {
        _confirmPin = '$_confirmPin$digit';
        if (_confirmPin.length == 4 && _confirmPin != _firstPin) {
          _errorMessage = 'PINs do not match. Re-enter your 4-digit PIN.';
        }
      } else {
        _firstPin = '$_firstPin$digit';
      }
    });
  }

  void _onBackspace() {
    if (_isConfirmStep && _errorMessage != null) {
      setState(() {
        _errorMessage = null;
        _confirmPin = '';
      });
      return;
    }
    if (_activePin.isEmpty) return;
    setState(() {
      _errorMessage = null;
      if (_isConfirmStep) {
        _confirmPin = _confirmPin.substring(0, _confirmPin.length - 1);
      } else {
        _firstPin = _firstPin.substring(0, _firstPin.length - 1);
      }
    });
  }

  void _startOver() {
    setState(() {
      _firstPin = '';
      _confirmPin = '';
      _isConfirmStep = false;
      _errorMessage = null;
    });
  }

  void _submit(MockAppController controller) {
    if (!_isConfirmStep) {
      if (_firstPin.length < 4) {
        setState(() {
          _errorMessage = 'Enter all 4 digits to continue.';
        });
        return;
      }
      setState(() {
        _isConfirmStep = true;
        _confirmPin = '';
        _errorMessage = null;
      });
      return;
    }

    if (_confirmPin.length < 4) {
      setState(() {
        _errorMessage = 'Enter all 4 digits to confirm.';
      });
      return;
    }

    if (_confirmPin != _firstPin) {
      setState(() {
        _errorMessage = 'PINs do not match. Re-enter your 4-digit PIN.';
      });
      return;
    }

    controller.configurePin(
      _firstPin,
      biometrics: _biometrics,
      autoLock: _autoLock,
    );

    if (widget.isFromSettings) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('App Lock updated (preview).')),
      );
      Navigator.of(context).maybePop();
    } else {
      controller.startOwnerSession(requireLock: false);
      Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
        SpRoutes.shell,
        (_) => false,
      );
    }
  }

  void _skip(MockAppController controller) {
    controller.startOwnerSession(requireLock: false);
    Navigator.of(context, rootNavigator: true).pushNamedAndRemoveUntil(
      SpRoutes.shell,
      (_) => false,
    );
  }

  void _handleBack() {
    if (widget.isFromSettings && _showPinEditor) {
      setState(() {
        _showPinEditor = false;
        _startOver();
      });
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final showSettingsPrefs = widget.isFromSettings && !_showPinEditor;

    return Scaffold(
      appBar: SpAppBar(
        title: widget.isFromSettings ? 'App Lock & Biometrics' : 'App Lock',
        showBack: widget.isFromSettings,
        onBack: widget.isFromSettings ? _handleBack : null,
        actions: [
          if (!widget.isFromSettings)
            TextButton(
              onPressed: () => _skip(controller),
              style: TextButton.styleFrom(
                foregroundColor: SpColors.navy,
                minimumSize: const Size(
                  SpTokens.minTouchTarget,
                  SpTokens.minTouchTarget,
                ),
              ),
              child: const Text('Skip', style: SpTypography.bodyStrong),
            ),
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: showSettingsPrefs
          ? _buildSettingsPrefsView(controller)
          : _buildPinEditorView(controller),
    );
  }

  Widget _buildSettingsPrefsView(MockAppController controller) {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SpTokens.space16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(SpTokens.space16),
                  decoration: BoxDecoration(
                    color: SpColors.surfaceCard,
                    borderRadius: BorderRadius.circular(SpTokens.radiusCard),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: SpColors.white,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_outline_rounded,
                          color: SpColors.navy,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: SpTokens.space12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SpStatusBadge(
                              label: controller.isPinConfigured
                                  ? '4-digit PIN active'
                                  : 'No PIN set',
                              emphasized: controller.isPinConfigured,
                            ),
                            const SizedBox(height: SpTokens.space8),
                            const Text(
                              'Protect showroom cash',
                              style: SpTypography.headlineMd,
                            ),
                            const SizedBox(height: SpTokens.space4),
                            Text(
                              'Keep cash totals, customer details, and installment ledgers hidden while idle.',
                              style: SpTypography.bodyMd.copyWith(
                                color: SpColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: SpTokens.space16),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: SpColors.navy,
                  title: const Text(
                    'Fingerprint unlock',
                    style: SpTypography.bodyStrong,
                  ),
                  subtitle: Text(
                    'Simulated preview toggle (PIN fallback stays available)',
                    style: SpTypography.labelSm.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  value: _biometrics,
                  onChanged: (value) {
                    setState(() => _biometrics = value);
                    controller.updateLockPreferences(biometrics: value);
                  },
                ),
                const Divider(),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeTrackColor: SpColors.navy,
                  title: const Text(
                    'Auto-lock after 1 minute',
                    style: SpTypography.bodyStrong,
                  ),
                  subtitle: Text(
                    'Locks when returning to the app',
                    style: SpTypography.labelSm.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  value: _autoLock,
                  onChanged: (value) {
                    setState(() => _autoLock = value);
                    controller.updateLockPreferences(autoLock: value);
                  },
                ),
                const Divider(),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(SpTokens.space16),
          decoration: const BoxDecoration(
            color: SpColors.white,
            border: Border(top: BorderSide(color: SpColors.borderSubtle)),
          ),
          child: SafeArea(
            top: false,
            child: SpPrimaryButton(
              label: controller.isPinConfigured
                  ? 'Change 4-digit PIN'
                  : 'Set 4-digit App PIN',
              onPressed: () {
                setState(() {
                  _firstPin = '';
                  _confirmPin = '';
                  _isConfirmStep = false;
                  _errorMessage = null;
                  _showPinEditor = true;
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPinEditorView(MockAppController controller) {
    final activePin = _activePin;
    final buttonLabel = !_isConfirmStep
        ? 'Continue'
        : widget.isFromSettings
            ? 'Save App Lock'
            : 'Enable App Lock';

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: SpTokens.space24,
                  vertical: SpTokens.space12,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: (constraints.maxHeight - 24).clamp(0, 1000),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _isConfirmStep ? 'Step 2 of 2' : 'Step 1 of 2',
                        style: SpTypography.labelSm.copyWith(
                          color: _isConfirmStep
                              ? SpColors.cyan
                              : SpColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        _isConfirmStep
                            ? 'Confirm 4-digit App PIN'
                            : 'Set 4-digit App PIN',
                        textAlign: TextAlign.center,
                        style: SpTypography.headlineLg,
                      ),
                      const SizedBox(height: SpTokens.space4),
                      Text(
                        _isConfirmStep
                            ? 'Re-enter the same 4 digits to confirm.'
                            : 'Lock showroom totals when your phone is idle.',
                        textAlign: TextAlign.center,
                        style: SpTypography.bodyMd.copyWith(
                          color: SpColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: SpTokens.space16),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: Semantics(
                          label: '${activePin.length} of 4 digits entered',
                          child: Row(
                            children: [
                              for (var i = 0; i < 4; i++) ...[
                                if (i > 0)
                                  const SizedBox(width: SpTokens.space12),
                                Expanded(
                                  child: _PinSlotBox(
                                    slotKey: Key('pin_slot_$i'),
                                    filled: i < activePin.length,
                                    focused: i == activePin.length,
                                    isConfirmStep: _isConfirmStep,
                                    isConfirmed: _isConfirmed,
                                    hasError: _errorMessage != null,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: SpTokens.space12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 36),
                        child: Center(
                          child: _buildStatusFeedback(),
                        ),
                      ),
                      const SizedBox(height: SpTokens.space12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 320),
                        child: SpPinKeypad(
                          showBiometric: false,
                          onDigit: _onDigit,
                          onBackspace: _onBackspace,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.all(SpTokens.space16),
          decoration: const BoxDecoration(
            color: SpColors.white,
            border: Border(top: BorderSide(color: SpColors.borderSubtle)),
          ),
          child: SafeArea(
            top: false,
            child: SpPrimaryButton(
              label: buttonLabel,
              onPressed: () => _submit(controller),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusFeedback() {
    if (_isConfirmed) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check_circle_rounded,
            size: 18,
            color: SpColors.cyan,
          ),
          const SizedBox(width: SpTokens.space8),
          Text(
            'PIN confirmed',
            style: SpTypography.bodyStrong.copyWith(color: SpColors.navy),
          ),
        ],
      );
    }
    if (_errorMessage != null) {
      return Text(
        _errorMessage!,
        textAlign: TextAlign.center,
        style: SpTypography.bodyStrong.copyWith(color: SpColors.errorText),
      );
    }
    if (_isConfirmStep) {
      return SpTextAction(
        label: 'Start over',
        onPressed: _startOver,
      );
    }
    return const SizedBox.shrink();
  }
}

class _PinSlotBox extends StatelessWidget {
  const _PinSlotBox({
    required this.slotKey,
    required this.filled,
    required this.focused,
    required this.isConfirmStep,
    required this.isConfirmed,
    required this.hasError,
  });

  final Key slotKey;
  final bool filled;
  final bool focused;
  final bool isConfirmStep;
  final bool isConfirmed;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final Color borderColor;
    final double borderWidth;
    final Color fillColor;

    if (hasError) {
      borderColor = SpColors.errorText;
      borderWidth = 1.75;
      fillColor = SpColors.errorSurface;
    } else if (isConfirmed) {
      borderColor = SpColors.cyan;
      borderWidth = 2.0;
      fillColor = SpColors.surfaceKpiCyan;
    } else if (isConfirmStep) {
      borderColor = SpColors.cyan;
      borderWidth = focused || filled ? 2.0 : 1.5;
      fillColor = SpColors.white;
    } else {
      borderColor =
          focused || filled ? SpColors.navy : SpColors.borderControl;
      borderWidth = focused ? 1.75 : 1.1;
      fillColor = SpColors.white;
    }

    return Container(
      key: slotKey,
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: BorderRadius.circular(SpTokens.radiusControl),
        border: Border.all(
          color: borderColor,
          width: borderWidth,
        ),
      ),
      child: Text(
        filled ? '•' : '–',
        style: SpTypography.headlineLg.copyWith(
          color: hasError
              ? SpColors.errorText
              : filled
                  ? SpColors.navy
                  : SpColors.textSecondary,
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
