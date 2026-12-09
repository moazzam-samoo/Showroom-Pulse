import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// The Settings sidebar footer: University of Sindh and IMCS logos, and the
/// final-year team that built the app. Kept simple and compact.
class DeveloperCredits extends StatelessWidget {
  const DeveloperCredits({super.key});

  static const team = ['Moazam Samoo', 'Shumaila Mustafa', 'Tameer Khyber'];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    // A little brighter than the muted line above it: near white on dark.
    final bright = isDark ? Colors.white.withValues(alpha: 0.85) : AppColors.lightTextSecondary;
    final border = isDark ? AppColors.darkBorderInput : AppColors.lightBorderLight;

    Widget logo(String asset, String label) => Tooltip(
          message: label,
          child: Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: border),
            ),
            child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          ),
        );

    return Container(
      key: const Key('developerCredits'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            logo('assets/about/uos_logo.png', 'University of Sindh'),
            const SizedBox(width: 8),
            logo('assets/about/imcs_logo.png', 'IMCS, University of Sindh'),
          ]),
          const SizedBox(height: 8),
          Text('Built and created by IMCS students',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 9.5, color: muted)),
          const SizedBox(height: 2),
          Text('University of Sindh, Jamshoro',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: bright)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: border),
          ),
          Text('Developers',
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: muted, letterSpacing: 0.5)),
          const SizedBox(height: 2),
          for (final name in team)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(name, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: text)),
            ),
        ],
      ),
    );
  }
}

// Authored by: Moazzam Samoo
