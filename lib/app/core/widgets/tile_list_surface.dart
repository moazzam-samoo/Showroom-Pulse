import 'package:flutter/material.dart';

/// Wrap a list of selectable `ListTile`s that sits inside a coloured
/// `Container` with this. ListTile paints its selected colour and ink
/// ripple on the nearest `Material`; without one in between, the
/// container hides them (Flutter asserts about it in debug builds).
class TileListSurface extends StatelessWidget {
  final Widget child;
  const TileListSurface({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Material(type: MaterialType.transparency, child: child);
}

// Authored by: Moazzam Samoo
