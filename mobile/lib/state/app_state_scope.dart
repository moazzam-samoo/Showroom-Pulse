import 'package:flutter/widgets.dart';

import 'mock_app_controller.dart';

class AppStateScope extends InheritedNotifier<MockAppController> {
  const AppStateScope({
    super.key,
    required MockAppController controller,
    required super.child,
  }) : super(notifier: controller);

  static MockAppController of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppStateScope>();
    assert(scope != null, 'No AppStateScope found in context.');
    return scope!.notifier!;
  }

  static MockAppController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStateScope>()?.notifier;

  static MockAppController read(BuildContext context) {
    final element =
        context.getElementForInheritedWidgetOfExactType<AppStateScope>();
    final scope = element?.widget as AppStateScope?;
    assert(scope != null, 'No AppStateScope found in context.');
    return scope!.notifier!;
  }
}
// Authored by: Moazzam Samoo
