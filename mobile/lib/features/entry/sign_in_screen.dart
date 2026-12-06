import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/navigation/sp_routes.dart';
import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';
import '../../core/widgets/sp_buttons.dart';
import '../../core/widgets/sp_debug_sheet.dart';
import '../../core/widgets/sp_labeled_field.dart';
import '../../core/widgets/sp_logo.dart';
import '../../core/widgets/sp_status_banner.dart';
import '../../data/fixtures/sample_fixtures.dart';
import '../../state/app_state_scope.dart';
import '../../state/mock_app_controller.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    this.submitDelay = const Duration(milliseconds: 160),
  });

  final Duration submitDelay;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  String? _emailError;
  String? _passwordError;
  String? _bannerError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final emailValid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    String? nextEmailError;
    String? nextPasswordError;

    if (!emailValid) {
      nextEmailError = 'Enter a valid email address.';
    }
    if (password.isEmpty) {
      nextPasswordError = 'Enter your password.';
    } else if (password.length < 8) {
      nextPasswordError = 'Password must be at least 8 characters.';
    }

    if (nextEmailError != null || nextPasswordError != null) {
      setState(() {
        _emailError = nextEmailError;
        _passwordError = nextPasswordError;
        _bannerError = null;
      });
      return;
    }

    setState(() {
      _emailError = null;
      _passwordError = null;
      _bannerError = null;
      _isSubmitting = true;
    });

    await Future<void>.delayed(widget.submitDelay);
    if (!mounted) return;

    final controller = AppStateScope.read(context);
    final result = controller.signIn(email, password);
    setState(() => _isSubmitting = false);

    final nav = Navigator.of(context);
    switch (result) {
      case SignInResult.successNeedsPinSetup:
        nav.pushReplacementNamed(SpRoutes.appLockSetup);
      case SignInResult.successLocked:
        nav.pushReplacementNamed(SpRoutes.appLock);
      case SignInResult.unassigned:
        nav.pushReplacementNamed(SpRoutes.workspace);
      case SignInResult.pendingDevice:
        nav.pushReplacementNamed(SpRoutes.deviceAccess);
      case SignInResult.invalidCredentials:
        setState(() {
          _bannerError = 'Incorrect email or password. Try again.';
        });
      case SignInResult.offline:
        setState(() {
          _bannerError =
              'Connection unavailable. Check your internet and try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: SpAppBar(
        title: 'Sign In',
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
                  const SizedBox(height: SpTokens.space8),
                  const Center(
                    child: SpLogo(size: 84, clearSpace: SpTokens.space8),
                  ),
                  const SizedBox(height: SpTokens.space12),
                  const Text(
                    'Sign in to Showroom Pulse',
                    textAlign: TextAlign.center,
                    style: SpTypography.headlineLg,
                  ),
                  const SizedBox(height: SpTokens.space4),
                  Text(
                    'Cloud owner sign-in',
                    textAlign: TextAlign.center,
                    style: SpTypography.bodyMd.copyWith(
                      color: SpColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: SpTokens.space24),
                  if (_bannerError != null) ...[
                    SpStatusBanner(
                      message: _bannerError!,
                      icon: Icons.error_outline_rounded,
                      tone: SpBannerTone.error,
                    ),
                    const SizedBox(height: SpTokens.space16),
                  ],
                  SpLabeledField(
                    label: 'Email',
                    controller: _emailController,
                    hintText: SampleFixtures.ownerEmail,
                    errorText: _emailError,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    enabled: !_isSubmitting,
                    onChanged: (_) {
                      if (_emailError != null || _bannerError != null) {
                        setState(() {
                          _emailError = null;
                          _bannerError = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: SpTokens.space16),
                  SpLabeledField(
                    label: 'Password',
                    controller: _passwordController,
                    hintText: 'Enter your password',
                    errorText: _passwordError,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    enabled: !_isSubmitting,
                    onChanged: (_) {
                      if (_passwordError != null || _bannerError != null) {
                        setState(() {
                          _passwordError = null;
                          _bannerError = null;
                        });
                      }
                    },
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: SpTokens.space8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SpTextAction(
                      label: 'Forgot password?',
                      underlined: true,
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pushNamed(
                                SpRoutes.recovery,
                                arguments: _emailController.text.trim(),
                              ),
                    ),
                  ),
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
                label: 'Sign In',
                isLoading: _isSubmitting,
                loadingLabel: 'Signing in...',
                onPressed: _submit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
