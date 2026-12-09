import 'package:flutter/material.dart';

import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';

class SpPinKeypad extends StatelessWidget {
  const SpPinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onBiometric,
    this.showBiometric = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final bool showBiometric;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _row([
          _digitButton('1'),
          _digitButton('2'),
          _digitButton('3'),
        ]),
        const SizedBox(height: SpTokens.space12),
        _row([
          _digitButton('4'),
          _digitButton('5'),
          _digitButton('6'),
        ]),
        const SizedBox(height: SpTokens.space12),
        _row([
          _digitButton('7'),
          _digitButton('8'),
          _digitButton('9'),
        ]),
        const SizedBox(height: SpTokens.space12),
        _row([
          showBiometric
              ? _actionButton(
                  tooltip: 'Fingerprint unlock',
                  icon: Icons.fingerprint_rounded,
                  onTap: onBiometric,
                )
              : const SizedBox.shrink(),
          _digitButton('0'),
          _actionButton(
            tooltip: 'Backspace',
            icon: Icons.backspace_outlined,
            onTap: onBackspace,
          ),
        ]),
      ],
    );
  }

  Widget _row(List<Widget> children) {
    return Row(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: SpTokens.space12),
          Expanded(child: children[i]),
        ],
      ],
    );
  }

  Widget _digitButton(String digit) {
    return Semantics(
      button: true,
      label: 'Digit $digit',
      child: Material(
        color: SpColors.surfaceCard,
        borderRadius: BorderRadius.circular(SpTokens.radiusControl),
        child: InkWell(
          onTap: () => onDigit(digit),
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          child: SizedBox(
            height: 54,
            child: Center(
              child: Text(
                digit,
                style: SpTypography.tabular(SpTypography.headlineMd),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Material(
        color: SpColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          side: const BorderSide(color: SpColors.borderSubtle),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(SpTokens.radiusControl),
          child: SizedBox(
            height: 54,
            child: Center(
              child: Icon(
                icon,
                size: 24,
                color: onTap == null ? SpColors.borderControl : SpColors.navy,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
