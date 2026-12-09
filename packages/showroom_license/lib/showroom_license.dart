/// Signed licenses for Showroom Pulse.
///
/// A license is a small JSON document signed with the developer's Ed25519
/// private key. The app holds only the public key, so it can check a license
/// offline but cannot make one.
library showroom_license;

export 'src/license_data.dart';
export 'src/license_policy.dart';
export 'src/license_token.dart';
export 'src/update_manifest.dart';
// Authored by: Moazzam Samoo
