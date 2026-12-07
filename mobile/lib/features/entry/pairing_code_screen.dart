import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../core/widgets/sp_labeled_field.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/cloud/pairing_client.dart';
import '../../state/app_state_scope.dart';
import 'qr_scanner.dart';

class PairingCodeScreen extends StatefulWidget {
  const PairingCodeScreen({
    super.key,
    this.verifyDelay = const Duration(milliseconds: 160),
  });

  final Duration verifyDelay;

  @override
  State<PairingCodeScreen> createState() => _PairingCodeScreenState();
}

class _PairingCodeScreenState extends State<PairingCodeScreen> {
  final TextEditingController _phoneNameController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  bool _scanTab = false;
  bool _isVerifying = false;
  bool _isScanning = false;
  String? _phoneNameError;
  String? _errorBanner;
  String? _scanBanner;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final model = await AppStateScope.read(context).deviceModel();
      if (mounted && _phoneNameController.text.isEmpty) _phoneNameController.text = model;
    });
  }

  @override
  void dispose() {
    _phoneNameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final phoneName = _phoneNameController.text.trim();
    if (phoneName.isEmpty) {
      setState(() {
        _phoneNameError = 'Enter a name for this phone.';
        _errorBanner = null;
      });
      return;
    }

    setState(() {
      _phoneNameError = null;
      _errorBanner = null;
      _isVerifying = true;
    });

    await Future<void>.delayed(widget.verifyDelay);
    if (!mounted) return;

    final controller = AppStateScope.read(context);
    final err = await controller.submitPairingCode(
      _codeController.text,
      phoneName: phoneName,
    );
    if (!mounted) return;

    setState(() => _isVerifying = false);
    if (err != null) {
      setState(() => _errorBanner = err);
      return;
    }

    Navigator.of(context).pushReplacementNamed(SpRoutes.deviceAccess);
  }

  Future<void> _scanQr() async {
    setState(() => _isScanning = true);
    final result = await AppStateScope.read(context).qrScanner.scan(context);
    if (!mounted) return;
    setState(() {
      _isScanning = false;
      switch (result) {
        case QrRead(:final payload):
          final code = PairingQr.codeOf(payload);
          if (code == null) {
            _errorBanner = 'This is not a Showroom Pulse pairing code.';
            _scanBanner = null;
          } else {
            _codeController.text = code;
            _errorBanner = null;
            _scanBanner = 'QR code read: $code. Tap Verify Pairing Code to continue.';
          }
          _scanTab = false;
        case QrCameraDenied():
          _errorBanner = 'Camera not allowed. Type the 6 digits instead.';
          _scanBanner = null;
          _scanTab = false;
        case QrCancelled():
          break;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SpAppBar(
        title: 'Enter Pairing Code',
        showBack: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Type code',
                          selected: !_scanTab,
                          showDot: true,
                          onTap: () => setState(() => _scanTab = false),
                        ),
                      ),
                      const SizedBox(width: SpTokens.space8),
                      Expanded(
                        child: _ModeTabButton(
                          label: 'Scan QR',
                          icon: Icons.qr_code_scanner_rounded,
                          selected: _scanTab,
                          onTap: () => setState(() => _scanTab = true),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: SpTokens.space16),
                  if (!_scanTab) ...[
                    SpKpiCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'From your showroom\'s Windows app',
                            style: SpTypography.bodyStrong,
                          ),
                          const SizedBox(height: SpTokens.space4),
                          Text(
                            'Open Windows: Settings → Cloud → Pair a phone on your branch PC. Enter the six-digit code below. Codes stay valid for 10 minutes and work only once.',
                            style: SpTypography.bodyMd.copyWith(
                              color: SpColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: SpTokens.space16),
                    if (_scanBanner != null) ...[
                      SpStatusBanner(
                        message: _scanBanner!,
                        icon: Icons.qr_code_rounded,
                        tone: SpBannerTone.info,
                      ),
                      const SizedBox(height: SpTokens.space16),
                    ],
                    if (_errorBanner != null) ...[
                      SpStatusBanner(
                        message: _errorBanner!,
                        icon: Icons.error_outline_rounded,
                        tone: SpBannerTone.error,
                      ),
                      const SizedBox(height: SpTokens.space16),
                    ],
                    SpLabeledField(
                      label: 'Phone name',
                      controller: _phoneNameController,
                      hintText: 'Owner Phone',
                      errorText: _phoneNameError,
                      textInputAction: TextInputAction.next,
                      enabled: !_isVerifying,
                      onChanged: (_) {
                        if (_phoneNameError != null) {
                          setState(() => _phoneNameError = null);
                        }
                      },
                    ),
                    const SizedBox(height: SpTokens.space16),
                    const Text(
                      'Six-digit pairing code',
                      style: SpTypography.bodyStrong,
                    ),
                    const SizedBox(height: SpTokens.space8),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 60),
                      child: TextField(
                        controller: _codeController,
                        enabled: !_isVerifying,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.done,
                        maxLength: 6,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) {
                          if (_errorBanner != null) {
                            setState(() => _errorBanner = null);
                          }
                        },
                        onSubmitted: (_) => _verify(),
                        style: SpTypography.tabular(
                          SpTypography.headlineLg.copyWith(letterSpacing: 8),
                        ),
                        decoration: InputDecoration(
                          counterText: '',
                          hintText: '482910',
                          hintStyle: SpTypography.tabular(
                            SpTypography.headlineLg.copyWith(
                              letterSpacing: 8,
                              color: SpColors.borderControl,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: SpTokens.space8),
                    const Text(
                      'Enter the code shown on your showroom computer.',
                      style: SpTypography.labelSm,
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(SpTokens.space24),
                      decoration: BoxDecoration(
                        color: SpColors.surfaceCard,
                        borderRadius:
                            BorderRadius.circular(SpTokens.radiusCard),
                        border: Border.all(color: SpColors.borderSubtle),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 56,
                            color: SpColors.navy,
                          ),
                          const SizedBox(height: SpTokens.space12),
                          const Text(
                            'Scan the QR on your PC',
                            style: SpTypography.headlineMd,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: SpTokens.space8),
                          Text(
                            'On your PC open Settings → Cloud → Pair a phone, then point the camera at the QR code.',
                            textAlign: TextAlign.center,
                            style: SpTypography.bodyMd.copyWith(
                              color: SpColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: SpTokens.space16),
                          SpPrimaryButton(
                            label: 'Open Camera',
                            icon: Icons.photo_camera_outlined,
                            isLoading: _isScanning,
                            loadingLabel: 'Opening camera...',
                            onPressed: _scanQr,
                          ),
                          const SizedBox(height: SpTokens.space8),
                          SpTextAction(
                            label: 'Type code manually instead',
                            onPressed: () => setState(() => _scanTab = false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(
              SpTokens.space16,
              SpTokens.space12,
              SpTokens.space16,
              SpTokens.space16,
            ),
            decoration: const BoxDecoration(
              color: SpColors.white,
              border: Border(top: BorderSide(color: SpColors.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  SpPrimaryButton(
                    label: 'Verify Pairing Code',
                    isLoading: _isVerifying,
                    loadingLabel: 'Verifying...',
                    onPressed: _scanTab ? null : _verify,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.showDot = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? SpColors.surfaceCard : SpColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          side: BorderSide(
            color: selected ? SpColors.navy : SpColors.borderControl,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: SpTokens.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: SpTokens.space12,
                vertical: SpTokens.space12,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (selected && showDot) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: SpColors.cyan,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: SpTokens.space8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 18, color: SpColors.navy),
                    const SizedBox(width: SpTokens.space8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: selected
                          ? SpTypography.bodyStrong
                          : SpTypography.bodyMd,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
