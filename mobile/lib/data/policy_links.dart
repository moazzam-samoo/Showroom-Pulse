const kDefaultPrivacyPageUrl = 'https://showroompulse.web.app/privacy/';
const kDefaultDeletionPageUrl =
    'https://showroompulse.web.app/account-deletion/';

const kPrivacyPageUrl = String.fromEnvironment(
  'SHOWROOM_PRIVACY_URL',
  defaultValue: kDefaultPrivacyPageUrl,
);
const kDeletionPageUrl = String.fromEnvironment(
  'SHOWROOM_DELETION_URL',
  defaultValue: kDefaultDeletionPageUrl,
);

Uri? publicPolicyUri(String url) {
  final uri = Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
      ? uri
      : null;
}
// Authored by: Moazzam Samoo
