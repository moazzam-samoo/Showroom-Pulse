import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:tahir_showroom/app/core/constants/app_assets.dart';
import 'package:tahir_showroom/app/core/constants/app_colors.dart';
import 'package:tahir_showroom/app/core/constants/app_spacing.dart';
import 'package:tahir_showroom/app/features/auth/presentation/widgets/login_card.dart';

/// Login View - Entry point for authentication
/// 
/// Analyzed from: Dark Theme UI/Login Page.png
/// - Centered login card on showroom background image
/// - Motorcycle icon in rounded container
/// - "Showroom Pulse" title + "Inventory Management System" subtitle
/// - Username and Password inputs with icons
/// - Cyan "Sign In" button
/// - Copyright footer
class LoginView extends StatelessWidget {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return KeyboardListener(
      focusNode: FocusNode()..requestFocus(),
      onKeyEvent: (KeyEvent event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? AppColors.darkBackground : AppColors.lightGradientDark,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: Image.asset(
                AppAssets.loginBackground,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.12),
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Login Card
                    const LoginCard(),

                    const SizedBox(height: AppSpacing.lg),

                    // Copyright footer
                    Text(
                      '© 2026 Showroom Pulse. All rights reserved.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: isDark ? 0.78 : 0.88),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Authored by: Moazzam Samoo
