import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_kpi_card.dart';
import '../../core/widgets/sp_labeled_field.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/sample_fixtures.dart';
import '../../state/app_scenarios.dart';
import '../../state/app_state_scope.dart';

class PasswordRecoveryScreen extends StatefulWidget {
  const PasswordRecoveryScreen({
    super.key,
    this.initialEmail,
    this.submitDelay = const Duration(milliseconds: 160),
  });

  final String? initialEmail;
  final Duration submitDelay;

  @override
  State<PasswordRecoveryScreen> createState() => _PasswordRecoveryScreenState();
}

class _PasswordRecoveryScreenState extends State<PasswordRecoveryScreen> {
  late final TextEditingController _emailController = TextEditingController(
    text: widget.initialEmail ?? '',
  );

  String? _emailError;
  String? _bannerError;
  bool _isSubmitting = false;
  bool _sentPreview = false;
  int _resendCount = 0;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendReset() async {
    final email = _emailController.text.trim();
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    if (!valid) {
      setState(() {
        _emailError = 'Enter a valid email address.';
        _bannerError = null;
      });
      return;
    }

    setState(() {
      _emailError = null;
      _bannerError = null;
      _isSubmitting = true;
    });

    await Future<void>.delayed(widget.submitDelay);
    if (!mounted) return;

    final controller = AppStateScope.read(context);
    final isOffline = controller.syncScenario == SyncScenario.offlineNoCache ||
        controller.syncScenario == SyncScenario.offlineCached ||
        email.toLowerCase() == SampleFixtures.offlineEmail;

    setState(() {
      _isSubmitting = false;
      if (isOffline) {
        _bannerError =
            'Connection unavailable. Check your internet and try again.';
      } else {
        _sentPreview = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SpAppBar(
        title: 'Password Recovery',
        showBack: true,
        actions: [
          if (kDebugMode)
            IconButton(
              tooltip: 'Preview Scenarios',
              onPressed: () => SpDebugSheet.show(context),
              icon: const Icon(Icons.tune_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(SpTokens.space16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Reset your password',
                    style: SpTypography.headlineLg,
                  ),
                  const SizedBox(height: SpTokens.space8),
                  Text(
                    'Enter the email linked to your Showroom Pulse owner account. We will simulate a one-time reset request.',
                    style: SpTypography.bodyMd.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: SpTokens.space24),
                  if (_bannerError != null) ...[
                    SpStatusBanner(
                      message: _bannerError!,
                      icon: Icons.cloud_off_outlined,
                      tone: SpBannerTone.error,
                    ),
                    const SizedBox(height: SpTokens.space16),
                  ],
                  if (!_sentPreview) ...[
                    SpLabeledField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: SampleFixtures.ownerEmail,
                      errorText: _emailError,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      enabled: !_isSubmitting,
                      onChanged: (_) {
                        if (_emailError != null || _bannerError != null) {
                          setState(() {
                            _emailError = null;
                            _bannerError = null;
                          });
                        }
                      },
                      onSubmitted: (_) => _sendReset(),
                    ),
                    const SizedBox(height: SpTokens.space16),
                    SpKpiCard(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 20,
                            color: SpColors.navy,
                          ),
                          const SizedBox(width: SpTokens.space12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Need branch PC help?',
                                  style: SpTypography.bodyStrong,
                                ),
                                const SizedBox(height: SpTokens.space4),
                                Text(
                                  'Open Settings → Cloud on your showroom\'s Windows PC to check which owner email is linked to your workspace.',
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
                  ] else ...[
                    SpKpiCard(
                      cyanTint: true,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.mark_email_read_outlined,
                            size: 24,
                            color: SpColors.navy,
                          ),
                          const SizedBox(width: SpTokens.space12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Preview: reset requested',
                                  style: SpTypography.headlineMd,
                                ),
                                const SizedBox(height: SpTokens.space8),
                                Text(
                                  'If ${_emailController.text.trim()} matches an owner account, a reset link would be sent (UI preview only — no email is sent).',
                                  style: SpTypography.bodyMd.copyWith(
                                    color: SpColors.textSecondary,
                                  ),
                                ),
                                if (_resendCount > 0) ...[
                                  const SizedBox(height: SpTokens.space8),
                                  Text(
                                    'Resent $_resendCount ${_resendCount == 1 ? 'time' : 'times'} (preview)',
                                    style: SpTypography.labelSm,
                                  ),
                                ],
                              ],
                            ),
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
            padding: const EdgeInsets.all(SpTokens.space16),
            decoration: const BoxDecoration(
              color: SpColors.white,
              border: Border(top: BorderSide(color: SpColors.borderSubtle)),
            ),
            child: SafeArea(
              top: false,
              child: _sentPreview
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SpPrimaryButton(
                          label: 'Return to Sign In',
                          onPressed: () {
                            final nav = Navigator.of(context);
                            if (nav.canPop()) {
                              nav.pop();
                            } else {
                              nav.pushReplacementNamed(SpRoutes.signIn);
                            }
                          },
                        ),
                        const SizedBox(height: SpTokens.space8),
                        Center(
                          child: SpTextAction(
                            label: 'Send link again',
                            onPressed: () => setState(() => _resendCount++),
                          ),
                        ),
                      ],
                    )
                  : SpPrimaryButton(
                      label: 'Send Reset Link',
                      isLoading: _isSubmitting,
                      loadingLabel: 'Sending request...',
                      onPressed: _sendReset,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
