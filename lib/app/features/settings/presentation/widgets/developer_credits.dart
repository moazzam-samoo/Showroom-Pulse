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
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final text = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;
    final border = isDark ? AppColors.darkBorderInput : AppColors.lightBorderLight;

    Widget logo(String asset, String label) => Tooltip(
          message: label,
          child: Container(
            width: 30,
            height: 30,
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            logo('assets/about/uos_logo.png', 'University of Sindh'),
            const SizedBox(width: 4),
            logo('assets/about/imcs_logo.png', 'IMCS, University of Sindh'),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Built by IMCS\nFinal Year Students',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: primary, height: 1.3),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Text('University of Sindh, Jamshoro', style: TextStyle(fontSize: 9.5, color: muted)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: border),
          ),
          Text('Developers',
              style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: muted, letterSpacing: 0.5)),
          const SizedBox(height: 4),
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
