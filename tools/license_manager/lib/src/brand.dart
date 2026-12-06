import 'package:flutter/material.dart';

const adminAppName = 'Showroom Pulse Admin';

class AdminBrandMark extends StatelessWidget {
  const AdminBrandMark({this.size = 48})
    : super(key: const Key('admin-brand-mark'));

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/app_logo.jpeg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}
