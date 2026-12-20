import 'api_client.dart';
import 'host_secret_store.dart';

/// Cloudflare credential storage.
///
/// The only supported connection method is a scoped Cloudflare API token
/// pasted by the user (see docs/ISSUE_CLOUDFLARE_AUTH_NO_FIXED_DOMAIN.md):
/// no fixed-domain OAuth app, redirect URI, authorization-code/PKCE flow,
/// pending-callback state, or token refresh exists here. Those legacy
/// storage keys are deleted on disconnect so an old OAuth session can
/// never be mistaken for an active connection.
///
/// Storage semantics are unchanged for every platform because everything
/// goes through [HostSecretStore]: encrypted Android Keystore / iOS
/// Keychain values on mobile (method-channel secret bridge), browser
/// storage on loopback Web origins, tab memory on hosted Web, and plain
/// in-memory storage elsewhere (desktop/tests).
abstract interface class CloudflareAuth {
  /// `'api_token'` once a token has been stored, otherwise `null`.
  String? get authMode;

  /// Stores [token] (trimmed) as the Cloudflare API token.
  ///
  /// Throws [ApiException] for an empty token without storing anything.
  Future<void> setApiToken(String token);

  /// Returns the stored API token only, or `null` when disconnected.
  Future<String?> accessToken();

  /// Clears the stored token and the account/project preferences.
  Future<void> disconnect();

  /// Local-only cleanup shared by disconnect and 401 handling.
  Future<void> clearLocalSession();

  Future<String?> readPreference(String key);
  Future<void> writePreference(String key, String value);
}

/// Token-only [CloudflareAuth] backed directly by a [HostSecretStore]
/// (defaults to [PlatformHostSecretStore]).
class CloudflareTokenSession implements CloudflareAuth {
  static const _apiTokenKey = 'cloudflare.api.token';
  static const _preferencePrefix = 'cloudflare.preference.';

  /// Keys written by the removed OAuth flow. Deleted whenever the local
  /// session is cleared so stale OAuth material never survives.
  static const _legacyOAuthKeys = [
    'cloudflare.oauth.session',
    'cloudflare.oauth.pending',
  ];

  final HostSecretStore _secretStore;
  String? _authMode;

  CloudflareTokenSession({HostSecretStore? secretStore})
    : _secretStore = secretStore ?? PlatformHostSecretStore();

  @override
  String? get authMode => _authMode;

  @override
  Future<void> setApiToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) {
      throw const ApiException('لطفاً توکن API کلودفلر را وارد کنید.');
    }
    await _secretStore.writeSecret(_apiTokenKey, clean);
    for (final key in _legacyOAuthKeys) {
      await _secretStore.deleteSecret(key);
    }
    _authMode = 'api_token';
  }

  @override
  Future<String?> accessToken() async {
    final token = await _secretStore.readSecret(_apiTokenKey);
    if (token == null || token.trim().isEmpty) {
      _authMode = null;
      return null;
    }
    _authMode = 'api_token';
    return token.trim();
  }

  @override
  Future<void> disconnect() => clearLocalSession();

  @override
  Future<void> clearLocalSession() async {
    _authMode = null;
    await _secretStore.deleteSecret(_apiTokenKey);
    for (final key in _legacyOAuthKeys) {
      await _secretStore.deleteSecret(key);
    }
    await _secretStore.deleteSecret('${_preferencePrefix}account');
    await _secretStore.deleteSecret('${_preferencePrefix}project');
  }

  @override
  Future<String?> readPreference(String key) =>
      _secretStore.readSecret('$_preferencePrefix$key');

  @override
  Future<void> writePreference(String key, String value) =>
      _secretStore.writeSecret('$_preferencePrefix$key', value);
}
