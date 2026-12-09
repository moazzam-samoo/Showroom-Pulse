import 'package:flutter/material.dart';

import '../../core/theme/sp_colors.dart';
import '../../core/theme/sp_tokens.dart';
import '../../core/theme/sp_typography.dart';
import '../../core/widgets/sp_app_bar.dart';

class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key});

  static const double _logoWidth = 84;
  static const double _uosLogoHeight = 106;
  static const double _imcsLogoHeight = 84;

  static const _developers = [
    (
      name: 'Moazam Samoo',
      roll: '2K23/CSM/76',
      role: 'Lead Developer',
      contribution: 'Full Stack Development (Back-end & Front-end)',
      icon: Icons.terminal_rounded,
    ),
    (
      name: 'Tameer Khyber',
      roll: '2K23/CSM/138',
      role: 'Back-end & Front-end Developer',
      contribution: null,
      icon: Icons.developer_mode_rounded,
    ),
    (
      name: 'Shumaila Mallah',
      roll: '2K23/CSM/130',
      role: 'Graphic & UI UX Designer & Front-end Developer',
      contribution: null,
      icon: Icons.design_services_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const SpAppBar(title: 'About Us', showBack: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(SpTokens.space24),
                    decoration: BoxDecoration(
                      color: SpColors.surfaceCard,
                      borderRadius: BorderRadius.circular(SpTokens.radiusCard),
                      border: Border.all(color: SpColors.borderSubtle),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Image.asset(
                                'assets/uos-logo.png',
                                width: _logoWidth,
                                height: _uosLogoHeight,
                                fit: BoxFit.contain,
                                semanticLabel: 'University of Sindh logo',
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: SpTokens.space12),
                              child: ExcludeSemantics(
                                child:
                                    Text('×', style: SpTypography.headlineMd),
                              ),
                            ),
                            Flexible(
                              child: Image.asset(
                                'assets/imcs_logo.png',
                                width: _logoWidth,
                                height: _imcsLogoHeight,
                                fit: BoxFit.contain,
                                semanticLabel: 'IMCS logo',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: SpTokens.space16),
                        const Text('Showroom Pulse',
                            textAlign: TextAlign.center,
                            style: SpTypography.headlineMd),
                        const SizedBox(height: SpTokens.space8),
                        const Text('Developed by Students of IMCS',
                            textAlign: TextAlign.center,
                            style: SpTypography.bodyStrong),
                        const SizedBox(height: SpTokens.space4),
                        const Text(
                          'Institute of Mathematics & Computer Science\n'
                          'University of Sindh, Jamshoro',
                          textAlign: TextAlign.center,
                          style: SpTypography.labelSm,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: SpTokens.space24),
                  const Text('Final-year Development Team',
                      style: SpTypography.bodyStrong),
                  const SizedBox(height: SpTokens.space12),
                  for (final person in _developers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: SpTokens.space12),
                      child: Container(
                        padding: const EdgeInsets.all(SpTokens.space16),
                        decoration: BoxDecoration(
                          border: Border.all(color: SpColors.borderSubtle),
                          borderRadius:
                              BorderRadius.circular(SpTokens.radiusCard),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              backgroundColor: SpColors.surfaceCard,
                              foregroundColor: SpColors.navy,
                              child: Icon(person.icon),
                            ),
                            const SizedBox(width: SpTokens.space12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(person.name,
                                      style: SpTypography.bodyStrong),
                                  Text(person.roll,
                                      style: SpTypography.labelSm),
                                  const SizedBox(height: SpTokens.space4),
                                  Text(person.role, style: SpTypography.bodyMd),
                                  if (person.contribution case final text?)
                                    Text(text, style: SpTypography.labelSm),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: SpTokens.space12),
                  const _AboutAppSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutAppSection extends StatelessWidget {
  const _AboutAppSection();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(SpTokens.space16),
      decoration: BoxDecoration(
        color: SpColors.surfaceCard,
        border: Border.all(color: SpColors.borderSubtle),
        borderRadius: BorderRadius.circular(SpTokens.radiusCard),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('About the App', style: SpTypography.headlineMd),
          SizedBox(height: SpTokens.space8),
          Text(
            'Showroom Pulse helps motorcycle showrooms manage stock, sales, '
            'installments and finances in one place.',
            style: SpTypography.bodyMd,
          ),
          SizedBox(height: SpTokens.space16),
          Text('Windows app', style: SpTypography.bodyStrong),
          Text(
            'Add bikes, record cash and installment sales, collect payments, '
            'and review customer records, expenses and reports. The Windows app works offline.',
            style: SpTypography.bodyMd,
          ),
          SizedBox(height: SpTokens.space12),
          Text('Cloud sync', style: SpTypography.bodyStrong),
          Text(
            'When Cloud is enabled, the Windows app syncs showroom updates online. '
            'Owners approve phone access from the showroom computer.',
            style: SpTypography.bodyMd,
          ),
          SizedBox(height: SpTokens.space12),
          Text('Android app', style: SpTypography.bodyStrong),
          Text(
            'Pair with the Windows app to view showroom records, get installment reminders '
            'and export PDF reports. The latest synced records remain available offline.',
            style: SpTypography.bodyMd,
          ),
        ],
      ),
    );
  }
}
// Authored by: Moazzam Samoo
