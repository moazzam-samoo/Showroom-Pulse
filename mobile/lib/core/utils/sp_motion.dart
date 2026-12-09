import 'package:flutter/material.dart';

/// Motion timing and curve tokens with reduced-motion fallback.
abstract final class SpMotion {
  static const Duration reveal = Duration(milliseconds: 160);
  static const Duration push = Duration(milliseconds: 220);
  static const Duration step = Duration(milliseconds: 200);
  static const Duration sheet = Duration(milliseconds: 240);
  static const Duration update = Duration(milliseconds: 140);
  static const Duration confirm = Duration(milliseconds: 180);
  static const Duration press = Duration(milliseconds: 100);
  static const Duration reduced = Duration(milliseconds: 90);

  static const Curve standardOut = Cubic(0.2, 0, 0, 1);
  static const Curve stepInOut = Cubic(0.4, 0, 0.2, 1);
  static const Curve easeOut = Curves.easeOut;

  static bool isReduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration duration(BuildContext context, Duration normal) =>
      isReduced(context) ? Duration.zero : normal;

  static Route<T> route<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    Duration duration = push,
    RouteSettings? settings,
  }) {
    final reduced = isReduced(context);
    return PageRouteBuilder<T>(
      settings: settings,
      pageBuilder: (ctx, animation, secondaryAnimation) => builder(ctx),
      transitionDuration: reduced ? reducedTransition : duration,
      reverseTransitionDuration: reduced ? reducedTransition : duration,
      transitionsBuilder: (ctx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: standardOut,
          reverseCurve: standardOut,
        );
        if (reduced) {
          return FadeTransition(opacity: curved, child: child);
        }
        return FadeTransition(
          opacity: curved,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.03, 0),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  static const Duration reducedTransition = Duration(milliseconds: 80);
}
// Authored by: Moazzam Samoo
