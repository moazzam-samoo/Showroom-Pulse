import 'package:flutter_test/flutter_test.dart';
import 'package:tahir_showroom/app/core/license/license_notice.dart';
import 'package:tahir_showroom/app/core/license/signed_license.dart';

void main() {
  test('an unhandled read-only error is shown once and marked handled', () {
    final shown = <LicenseReadOnlyException>[];
    final handler = readOnlyErrorHandler(shown.add);
    const e = LicenseReadOnlyException(LicenseCheck(LicenseState.readOnly));
    expect(handler(e, StackTrace.empty), isTrue);
    expect(shown, [e]);
  });

  test('other errors are left to the default handling', () {
    final shown = <LicenseReadOnlyException>[];
    final handler = readOnlyErrorHandler(shown.add);
    expect(handler(StateError('x'), StackTrace.empty), isFalse);
    expect(shown, isEmpty);
  });
}
// Authored by: Moazzam Samoo
