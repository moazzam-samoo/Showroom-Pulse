const kPrivacyPageUrl = String.fromEnvironment('SHOWROOM_PRIVACY_URL');
const kDeletionPageUrl = String.fromEnvironment('SHOWROOM_DELETION_URL');

Uri? publicPolicyUri(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? uri
      : null;
}
// Authored by: Moazzam Samoo
