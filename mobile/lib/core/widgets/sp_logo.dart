import 'package:flutter/material.dart';

import '../theme/sp_tokens.dart';

class SpLogo extends StatelessWidget {
  const SpLogo({
    super.key,
    this.size = 72,
    this.clearSpace = SpTokens.space8,
  });

  final double size;
  final double clearSpace;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.all(clearSpace),
      child: Semantics(
        label: 'Showroom Pulse logo',
        image: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(SpTokens.radiusCard),
          child: Image.asset(
            'assets/app_logo.jpeg',
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
