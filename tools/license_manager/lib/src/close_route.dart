import 'package:flutter/widgets.dart';

/// Closes the dialog [context] is in, with [result], after a save. A menu or
/// date picker the user opened while the save ran is closed first, so the
/// result never goes to it.
void closeOwnRoute<T>(BuildContext context, [T? result]) {
  final own = ModalRoute.of(context);
  if (own == null || !own.isActive) return;
  final navigator = Navigator.of(context);
  navigator.popUntil((route) => route == own);
  navigator.pop(result);
}
// Authored by: Moazzam Samoo
