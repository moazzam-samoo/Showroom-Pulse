import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:showroom_license/showroom_license.dart';

/// The update public key (Ed25519, base64). Its private half is
/// `%USERPROFILE%\.showroom_pulse\update_signing.key` on the developer PC
/// (`license_admin update-public-key` prints it). Separate from the license key.
const updatePublicKey = 'ZJtAPnaU4O1raHMMRolnGLI/CV/hPRPtUttFFXg0B5s=';

/// The release Windows is offered: the signed manifest and the notes.
class ReleaseInfo {
  const ReleaseInfo({
    required this.id,
    required this.manifestText,
    required this.signature,
    this.status = 'published',
    this.summary = '',
    this.whatsNew = const [],
    this.fixes = const [],
    this.beforeUpdating = const [],
  });

  final String id;

  /// The canonical manifest text that was signed.
  final String manifestText;
  final String signature;
  final String status;
  final String summary;
  final List<String> whatsNew;
  final List<String> fixes;
  final List<String> beforeUpdating;

  static List<String> _list(Object? v) => v is List ? [for (final x in v) if (x is String) x] : const [];

  static ReleaseInfo fromDoc(String id, Map<String, dynamic> d) {
    final notes = d['notes'] is Map ? d['notes'] as Map : const {};
    return ReleaseInfo(
      id: id,
      manifestText: d['manifest'] as String? ?? '',
      signature: d['signature'] as String? ?? '',
      status: d['status'] as String? ?? '',
      summary: d['summary'] as String? ?? '',
      whatsNew: _list(notes['whatsNew']),
      fixes: _list(notes['fixes']),
      beforeUpdating: _list(notes['beforeUpdating']),
    );
  }

  /// The manifest, only if the update key signed it and it is published.
  /// Throws [LicenseException] otherwise: nothing from an unsigned record is used.
  UpdateManifest verified({String publicKey = updatePublicKey}) {
    if (status != 'published') throw const LicenseException('This release was withdrawn.');
    return UpdateManifest.verify(manifestText, signature, publicKey);
  }
}

/// Where the updater asks for the current release.
abstract class ReleaseFeed {
  /// The active release of the stable x64 channel, or null when none.
  /// Throws when the feed cannot be read (offline).
  Future<ReleaseInfo?> latest();
}

/// `windows_release_channels/stable-x64` → `windows_releases/<activeReleaseId>`:
/// public reads, no login (Lifetime and Cloud PCs alike).
class FirestoreReleaseFeed implements ReleaseFeed {
  FirestoreReleaseFeed([FirebaseFirestore? db]) : _db = db;
  final FirebaseFirestore? _db;

  static const timeout = Duration(seconds: 15);

  @override
  Future<ReleaseInfo?> latest() async {
    final db = _db ?? FirebaseFirestore.instance;
    final channel = await db.doc('windows_release_channels/stable-x64').get(const GetOptions(source: Source.server)).timeout(timeout);
    final id = channel.data()?['activeReleaseId'];
    if (id is! String || id.isEmpty) return null;
    final release = await db.doc('windows_releases/$id').get(const GetOptions(source: Source.server)).timeout(timeout);
    final data = release.data();
    return data == null ? null : ReleaseInfo.fromDoc(id, data);
  }
}

// Authored by: Moazzam Samoo
