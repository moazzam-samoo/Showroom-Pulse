import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// The Settings sidebar footer: University of Sindh and IMCS logos, and the
/// final-year team that built the app.
class DeveloperCredits extends StatelessWidget {
  const DeveloperCredits({super.key});

  static const team = [
    (name: 'Moazam Samoo', initials: 'MS', lead: true, colors: [Color(0xFF06B6D4), Color(0xFF2563EB)]),
    (name: 'Shumaila Mustafa', initials: 'SM', lead: false, colors: [Color(0xFFA855F7), Color(0xFFEC4899)]),
    (name: 'Tameer Khyber', initials: 'TK', lead: false, colors: [Color(0xFF10B981), Color(0xFF0EA5E9)]),
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.darkPrimary : AppColors.lightPrimary;
    final text = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final muted = isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    Widget logo(String asset, String label) => Tooltip(
          message: label,
          child: Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              border: Border.all(color: primary.withValues(alpha: 0.35)),
              boxShadow: [BoxShadow(color: primary.withValues(alpha: isDark ? 0.35 : 0.18), blurRadius: 10)],
            ),
            child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
          ),
        );

    return Container(
      key: const Key('developerCredits'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [primary.withValues(alpha: 0.14), const Color(0xFF6366F1).withValues(alpha: 0.08)]
              : [AppColors.lightPrimaryLight, const Color(0xFFF3E8FF)],
        ),
        border: Border.all(color: primary.withValues(alpha: isDark ? 0.28 : 0.20)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [
            SizedBox(
              width: 58,
              height: 34,
              child: Stack(children: [
                logo('assets/about/uos_logo.png', 'University of Sindh'),
                Positioned(left: 24, child: logo('assets/about/imcs_logo.png', 'IMCS, University of Sindh')),
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ShaderMask(
                  shaderCallback: (r) => LinearGradient(colors: [primary, const Color(0xFF8B5CF6)]).createShader(r),
                  child: const Text('Built by IMCS',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white, height: 1.2)),
                ),
                Text('Final Year Project · University of Sindh',
                    style: TextStyle(fontSize: 9.5, color: muted, height: 1.3),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [primary.withValues(alpha: 0.5), primary.withValues(alpha: 0.0)]),
            ),
          ),
          const SizedBox(height: 8),
          Text('DEVELOPERS',
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: muted, letterSpacing: 1.4)),
          const SizedBox(height: 6),
          for (final d in team)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: d.colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  child: Text(d.initials,
                      style: const TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(d.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: text)),
                ),
                if (d.lead) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Lead', style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w700, color: primary)),
                  ),
                ],
              ]),
            ),
        ],
      ),
    );
  }
}

// Authored by: Moazzam Samoo
