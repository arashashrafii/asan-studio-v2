import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';
import 'host_secret_store.dart';
import 'cloudflare_oauth_web_stub.dart'
    if (dart.library.js_interop) 'cloudflare_oauth_web.dart'
    as web_oauth;

abstract interface class CloudflareOAuthBridge {
  void prepareAuthorization();
  Future<String?> readSecret(String key);
  Future<void> writeSecret(String key, String value);
  Future<void> deleteSecret(String key);
  Future<String> launchAuthorization(String url);
  Future<String?> takePendingCallback();
  Stream<String> get incomingCallbacks;
}

abstract interface class CloudflareAuth {
  bool get configured;
  String? get authMode;
  Stream<String> get incomingCallbacks;
  Future<void> connect();
  Future<void> setApiToken(String token);
  Future<bool> hasPendingAuthorization();
  Future<void> completePendingAuthorization();
  Future<void> completeAuthorizationWithCallback(String callbackUrl);
  Future<void> cancelPendingAuthorization();
  Future<String?> accessToken();
  Future<void> disconnect();
  Future<void> clearLocalSession();
  Future<String?> readPreference(String key);
  Future<void> writePreference(String key, String value);
}

class MethodChannelCloudflareOAuthBridge implements CloudflareOAuthBridge {
  static const _channel = MethodChannel('com.asanstudio/cloudflare_oauth');
  final Map<String, String> _fallbackSecrets = {};
  final StreamController<String> _incomingController =
      StreamController<String>.broadcast();
  bool _handlerBound = false;

  MethodChannelCloudflareOAuthBridge() {
    _ensureHandlerBound();
  }

  void _ensureHandlerBound() {
    if (_handlerBound) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'oauth.onCallback' && call.arguments is String) {
        final url = (call.arguments as String).trim();
        if (url.isNotEmpty) {
          _incomingController.add(url);
        }
      }
    });
  }

  @override
  Stream<String> get incomingCallbacks => _incomingController.stream;

  @override
  void prepareAuthorization() {}

  bool get _isMobileNative =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void _requireMobileNative() {
    if (!_isMobileNative) {
      throw const ApiException(
        'اتصال Cloudflare با OAuth در این پلتفرم از طریق این کانال پشتیبانی نمی‌شود.',
      );
    }
  }

  @override
  Future<String?> readSecret(String key) async {
    _requireMobileNative();
    try {
      return await _channel.invokeMethod<String>('secure.read', {'key': key});
    } on MissingPluginException {
      return _fallbackSecrets[key];
    }
  }

  @override
  Future<String> launchAuthorization(String url) async {
    _requireMobileNative();
    late final String? callback;
    try {
      callback = await _channel
          .invokeMethod<String>('oauth.launch', {'url': url})
          .timeout(const Duration(minutes: 5));
    } on MissingPluginException {
      final launched = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const ApiException('مرورگر سیستم برای ورود Cloudflare باز نشد.');
      }
      throw const ApiException(
        'صفحهٔ ورود Cloudflare در مرورگر باز شد. پس از تأیید دسترسی به برنامه برگردید.',
      );
    } on TimeoutException {
      await _channel.invokeMethod<void>('oauth.cancel');
      throw const ApiException(
        'ورود Cloudflare به‌طور خودکار بازگشت نکرد؛ اگر ورود را در مرورگر تأیید کرده‌اید نشانی بازگشت را وارد کنید یا دوباره تلاش نمایید.',
      );
    }
    if (callback == null) {
      throw const ApiException(
        'پنجرهٔ ورود بسته شد یا لینک بازگشت به برنامه منتقل نشد. اگر ورود را در مرورگر تأیید کرده‌اید نشانی بازگشت را وارد کنید.',
      );
    }
    return callback;
  }

  @override
  Future<void> writeSecret(String key, String value) async {
    _requireMobileNative();
    try {
      await _channel.invokeMethod<void>('secure.write', {
        'key': key,
        'value': value,
      });
    } on MissingPluginException {
      _fallbackSecrets[key] = value;
    }
  }

  @override
  Future<void> deleteSecret(String key) async {
    _requireMobileNative();
    _fallbackSecrets.remove(key);
    try {
      await _channel.invokeMethod<void>('secure.delete', {'key': key});
    } on MissingPluginException {
      // Ignore on targets without a native keychain channel handler.
    }
  }

  @override
  Future<String?> takePendingCallback() async {
    _requireMobileNative();
    try {
      return await _channel.invokeMethod<String>('oauth.takeCallback');
    } on MissingPluginException {
      return null;
    }
  }
}

class LocalNativeCloudflareOAuthBridge implements CloudflareOAuthBridge {
  final Map<String, String> _secrets = {};

  @override
  Stream<String> get incomingCallbacks => const Stream.empty();

  @override
  void prepareAuthorization() {}

  @override
  Future<String?> readSecret(String key) async => _secrets[key];

  @override
  Future<void> writeSecret(String key, String value) async {
    _secrets[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    _secrets.remove(key);
  }

  @override
  Future<String> launchAuthorization(String url) async {
    final launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw const ApiException('مرورگر سیستم برای ورود Cloudflare باز نشد.');
    }
    throw const ApiException(
      'صفحهٔ ورود Cloudflare در مرورگر باز شد. پس از تأیید دسترسی، لینک بازگشت را از مرورگر کپی کرده و در کادر پایین وارد کنید.',
    );
  }

  @override
  Future<String?> takePendingCallback() async => null;
}

class WebCloudflareOAuthBridge implements CloudflareOAuthBridge {
  @override
  Stream<String> get incomingCallbacks => const Stream.empty();

  @override
  void prepareAuthorization() => web_oauth.prepareAuthorization();

  @override
  Future<String?> readSecret(String key) => key == _pendingAuthorizationKey
      ? web_oauth.readSecret(key)
      : _hostSecrets.readSecret(key);

  @override
  Future<void> writeSecret(String key, String value) =>
      key == _pendingAuthorizationKey
          ? web_oauth.writeSecret(key, value)
          : _hostSecrets.writeSecret(key, value);

  @override
  Future<void> deleteSecret(String key) => key == _pendingAuthorizationKey
      ? web_oauth.deleteSecret(key)
      : _hostSecrets.deleteSecret(key);

  @override
  Future<String> launchAuthorization(String url) =>
      web_oauth.launchAuthorization(url);

  @override
  Future<String?> takePendingCallback() async => null;
}

final _hostSecrets = PlatformHostSecretStore();
const _pendingAuthorizationKey = 'cloudflare.oauth.pending';

class CloudflareOAuthSession implements CloudflareAuth {
  static const _authorizationEndpoint =
      'https://dash.cloudflare.com/oauth2/auth';
  static const _tokenEndpoint = 'https://dash.cloudflare.com/oauth2/token';
  static const _revokeEndpoint = 'https://dash.cloudflare.com/oauth2/revoke';
  static const _scopes =
      'account-settings.read page.read page.write offline_access';
  static const _sessionKey = 'cloudflare.oauth.session';
  static const _apiTokenKey = 'cloudflare.api.token';
  static const _pendingKey = _pendingAuthorizationKey;
  static const _preferencePrefix = 'cloudflare.preference.';

  static const defaultPublicClientId = '19daf717fdf794dfcc0020abfc08dcd7';
  static const defaultRedirectUri =
      'https://asan-studio.raynab.ir/oauth/callback';
  static const _envClientId = String.fromEnvironment(
    'CLOUDFLARE_OAUTH_CLIENT_ID',
  );
  static const _envRedirectUri = String.fromEnvironment(
    'CLOUDFLARE_OAUTH_REDIRECT_URI',
  );

  final String clientId;
  final String redirectUri;
  final CloudflareOAuthBridge bridge;
  final http.Client _http;
  final DateTime Function() _now;
  final bool _allowWebRelayFallback;
  final Uri Function(String relayPath) _resolveRelayUri;
  String? _authMode;

  CloudflareOAuthSession({
    String? clientId,
    String? redirectUri,
    CloudflareOAuthBridge? bridge,
    http.Client? httpClient,
    DateTime Function()? now,
    bool? allowWebRelayFallback,
    Uri Function(String relayPath)? resolveRelayUri,
  }) : clientId =
           (clientId ??
                   (_envClientId.trim().isNotEmpty
                       ? _envClientId
                       : defaultPublicClientId))
               .trim(),
       redirectUri =
           (redirectUri ??
                   (_envRedirectUri.trim().isNotEmpty
                       ? _envRedirectUri
                       : defaultRedirectUri))
               .trim(),
       bridge = bridge ?? _defaultOAuthBridge(),
       _http = httpClient ?? http.Client(),
       _now = now ?? DateTime.now,
       _allowWebRelayFallback = allowWebRelayFallback ?? kIsWeb,
       _resolveRelayUri =
           resolveRelayUri ?? ((path) => Uri.base.resolve(path));

  @override
  bool get configured {
    final uri = Uri.tryParse(redirectUri);
    return clientId.isNotEmpty &&
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.path == '/oauth/callback' &&
        uri.userInfo.isEmpty &&
        uri.query.isEmpty &&
        uri.fragment.isEmpty;
  }

  @override
  String? get authMode => _authMode;

  @override
  Stream<String> get incomingCallbacks => bridge.incomingCallbacks;

  @override
  Future<void> setApiToken(String token) async {
    final clean = token.trim();
    if (clean.isEmpty) {
      throw const ApiException('لطفاً توکن API کلودفلر را وارد کنید.');
    }
    await bridge.writeSecret(_apiTokenKey, clean);
    await bridge.deleteSecret(_pendingKey);
    await bridge.deleteSecret(_sessionKey);
    _authMode = 'api_token';
  }

  @override
  Future<void> connect() async {
    _requireConfigured();
    bridge.prepareAuthorization();
    final state = _randomUrlSafe(32);
    String verifier;
    String challenge;
    do {
      verifier = _randomUrlSafe(32);
      challenge = base64Url
          .encode(sha256.convert(utf8.encode(verifier)).bytes)
          .replaceAll('=', '');
    } while (!RegExp(r'^[A-Za-z0-9]').hasMatch(challenge));
    final pending = jsonEncode({'state': state, 'verifier': verifier});
    await bridge.writeSecret(_pendingKey, pending);

    final authorizationUri = Uri.parse(_authorizationEndpoint).replace(
      queryParameters: {
        'client_id': clientId,
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': _scopes,
        'state': state,
        'code_challenge': challenge,
        'code_challenge_method': 'S256',
      },
    );

    // Keep _pendingKey intact if launchAuthorization does not return a callback
    // so the user can finish via manual callback URL or delayed app-link resume.
    final callback = await bridge.launchAuthorization(
      authorizationUri.toString(),
    );
    await _completeAuthorization(callback, pending);
  }

  @override
  Future<bool> hasPendingAuthorization() async {
    if (!configured) return false;
    final pending = await bridge.readSecret(_pendingKey);
    return pending != null && pending.isNotEmpty;
  }

  @override
  Future<void> completePendingAuthorization() async {
    final pending = await bridge.readSecret(_pendingKey);
    if (pending == null) return;
    final callback = await bridge.takePendingCallback();
    if (callback == null) return;
    await _completeAuthorization(callback, pending);
  }

  @override
  Future<void> completeAuthorizationWithCallback(String callbackUrl) async {
    _requireConfigured();
    final pending = await bridge.readSecret(_pendingKey);
    if (pending == null || pending.isEmpty) {
      throw const ApiException(
        'نشست ورود در انتظار یافت نشد؛ ابتدا روی Connect Cloudflare بزنید.',
      );
    }
    await _completeAuthorization(callbackUrl.trim(), pending);
  }

  @override
  Future<void> cancelPendingAuthorization() async {
    await bridge.deleteSecret(_pendingKey);
  }

  Future<void> _completeAuthorization(
    String rawCallback,
    String pendingJson,
  ) async {
    final pending = _decodeObject(pendingJson);
    final callback = Uri.tryParse(rawCallback);
    if (callback == null || !_isExpectedCallback(callback)) {
      await bridge.deleteSecret(_pendingKey);
      throw const ApiException('نشانی بازگشت OAuth معتبر نیست.');
    }
    final parameters = callback.queryParametersAll;
    if (parameters['state']?.length != 1 ||
        parameters['state']!.single != pending['state']) {
      await bridge.deleteSecret(_pendingKey);
      throw const ApiException('تأیید state در بازگشت OAuth ناموفق بود.');
    }
    final providerError = parameters['error']?.singleOrNull;
    if (providerError != null) {
      await bridge.deleteSecret(_pendingKey);
      throw const ApiException('ورود Cloudflare لغو شد یا مجوز داده نشد.');
    }
    final codeValues = parameters['code'];
    final code = codeValues?.length == 1 ? codeValues!.single : null;
    final verifier = pending['verifier'];
    if (code is! String || code.isEmpty || verifier is! String) {
      await bridge.deleteSecret(_pendingKey);
      throw const ApiException('کد مجوز OAuth در پاسخ Cloudflare وجود ندارد.');
    }

    final response = await _postOAuthForm(
      directUrl: _tokenEndpoint,
      relayPath: '/api/cloudflare-oauth/token',
      body: {
        'grant_type': 'authorization_code',
        'client_id': clientId,
        'code': code,
        'redirect_uri': redirectUri,
        'code_verifier': verifier,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      await bridge.deleteSecret(_pendingKey);
      final detail = _extractOAuthError(response.body);
      throw ApiException(
        detail != null
            ? 'تبادل کد ورود Cloudflare ناموفق بود: $detail'
            : 'تبادل کد ورود Cloudflare ناموفق بود (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    final token = _decodeObject(response.body);
    final accessToken = token['access_token'];
    final refreshToken = token['refresh_token'];
    final expiresIn = token['expires_in'];
    if (accessToken is! String ||
        accessToken.isEmpty ||
        refreshToken is! String ||
        refreshToken.isEmpty ||
        expiresIn is! num ||
        expiresIn <= 0) {
      await bridge.deleteSecret(_pendingKey);
      throw const ApiException(
        'پاسخ OAuth Cloudflare فاقد توکن یا زمان انقضای معتبر است.',
      );
    }
    await bridge.writeSecret(
      _sessionKey,
      jsonEncode({
        'access_token': accessToken,
        'refresh_token': refreshToken,
        'expires_at': _now()
            .add(Duration(seconds: expiresIn.toInt()))
            .millisecondsSinceEpoch,
      }),
    );
    await bridge.deleteSecret(_apiTokenKey);
    await bridge.deleteSecret(_pendingKey);
    _authMode = 'oauth';
  }

  Future<http.Response> _postOAuthForm({
    required String directUrl,
    required String relayPath,
    required Map<String, String> body,
  }) async {
    try {
      return await _http
          .post(
            Uri.parse(directUrl),
            headers: const {'Accept': 'application/json'},
            body: body,
          )
          .timeout(const Duration(seconds: 30));
    } on http.ClientException catch (directError) {
      if (!_allowWebRelayFallback) {
        rethrow;
      }
      final relayUri = _resolveRelayUri(relayPath);
      try {
        return await _http
            .post(
              relayUri,
              headers: const {'Accept': 'application/json'},
              body: body,
            )
            .timeout(const Duration(seconds: 30));
      } catch (_) {
        throw directError;
      }
    }
  }

  @override
  Future<String?> accessToken() async {
    final apiToken = await bridge.readSecret(_apiTokenKey);
    if (apiToken != null && apiToken.trim().isNotEmpty) {
      _authMode = 'api_token';
      return apiToken.trim();
    }
    if (!configured) {
      _authMode = null;
      return null;
    }
    final rawSession = await bridge.readSecret(_sessionKey);
    if (rawSession == null) {
      _authMode = null;
      return null;
    }
    final session = _decodeObject(rawSession);
    final access = session['access_token'];
    final refresh = session['refresh_token'];
    final expiry = session['expires_at'];
    if (access is! String || refresh is! String || expiry is! num) {
      await clearLocalSession();
      throw const ApiException(
        'اطلاعات ورود Cloudflare معتبر نیست؛ دوباره متصل شوید.',
      );
    }
    _authMode = 'oauth';
    if (_now().millisecondsSinceEpoch + 60000 < expiry) return access;
    return _refreshAccessToken(session, refresh);
  }

  Future<String> _refreshAccessToken(
    Map<String, dynamic> session,
    String refreshToken,
  ) async {
    final response = await _postOAuthForm(
      directUrl: _tokenEndpoint,
      relayPath: '/api/cloudflare-oauth/token',
      body: {
        'grant_type': 'refresh_token',
        'client_id': clientId,
        'refresh_token': refreshToken,
      },
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 400 || response.statusCode == 401) {
        await clearLocalSession();
        throw const ApiException(
          'ورود Cloudflare منقضی شده است؛ برای ادامه دوباره متصل شوید.',
          statusCode: 401,
        );
      }
      throw ApiException(
        'تازه‌سازی ورود Cloudflare ناموفق بود (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    final token = _decodeObject(response.body);
    final access = token['access_token'];
    final expiresIn = token['expires_in'];
    if (access is! String ||
        access.isEmpty ||
        expiresIn is! num ||
        expiresIn <= 0) {
      throw const ApiException('پاسخ تازه‌سازی Cloudflare معتبر نیست.');
    }
    final updated = {
      'access_token': access,
      'refresh_token': token['refresh_token'] is String
          ? token['refresh_token']
          : refreshToken,
      'expires_at': _now()
          .add(Duration(seconds: expiresIn.toInt()))
          .millisecondsSinceEpoch,
    };
    await bridge.writeSecret(_sessionKey, jsonEncode(updated));
    _authMode = 'oauth';
    return access;
  }

  @override
  Future<void> disconnect() async {
    Object? revokeError;
    String? rawSession;
    try {
      rawSession = await bridge.readSecret(_sessionKey);
    } catch (error) {
      revokeError = error;
    }
    if (rawSession != null && configured) {
      try {
        final session = _decodeObject(rawSession);
        final refresh = session['refresh_token'];
        if (refresh is String && refresh.isNotEmpty) {
          final response = await _postOAuthForm(
            directUrl: _revokeEndpoint,
            relayPath: '/api/cloudflare-oauth/revoke',
            body: {
              'client_id': clientId,
              'token': refresh,
              'token_type_hint': 'refresh_token',
            },
          );
          if (response.statusCode < 200 || response.statusCode >= 300) {
            revokeError = ApiException(
              'لغو مجوز Cloudflare ناموفق بود (HTTP ${response.statusCode}).',
              statusCode: response.statusCode,
            );
          }
        }
      } catch (error) {
        revokeError = error;
      }
    }
    try {
      await clearLocalSession();
    } catch (error) {
      throw ApiException(
        'پاک‌کردن اطلاعات ورود محلی Cloudflare ناموفق بود: $error',
      );
    }
    if (revokeError != null) {
      throw ApiException(
        'ورود محلی پاک شد، اما مجوز Cloudflare لغو نشد: $revokeError',
      );
    }
  }

  @override
  Future<void> clearLocalSession() async {
    _authMode = null;
    await bridge.deleteSecret(_sessionKey);
    await bridge.deleteSecret(_apiTokenKey);
    await bridge.deleteSecret(_pendingKey);
    await bridge.deleteSecret('${_preferencePrefix}account');
    await bridge.deleteSecret('${_preferencePrefix}project');
  }

  @override
  Future<String?> readPreference(String key) =>
      bridge.readSecret('$_preferencePrefix$key');

  @override
  Future<void> writePreference(String key, String value) =>
      bridge.writeSecret('$_preferencePrefix$key', value);

  void _requireConfigured() {
    if (!configured) {
      throw const ApiException(
        'ورود Cloudflare با OAuth در این نسخه پیکربندی نشده است. برای فعال شدن، متغیرهای CLOUDFLARE_OAUTH_CLIENT_ID و CLOUDFLARE_OAUTH_REDIRECT_URI باید هنگام ساخت برنامه تنظیم شوند.',
      );
    }
  }

  bool _isExpectedCallback(Uri callback) {
    final expected = Uri.parse(redirectUri);
    return callback.scheme == expected.scheme &&
        callback.host == expected.host &&
        (callback.path == expected.path ||
            callback.path == '${expected.path}/') &&
        (callback.hasPort ? callback.port == 443 : true) &&
        callback.userInfo.isEmpty &&
        callback.fragment.isEmpty;
  }

  String _randomUrlSafe(int byteCount) {
    final random = Random.secure();
    final bytes = List<int>.generate(byteCount, (_) => random.nextInt(256));
    return base64Url.encode(bytes).replaceAll('=', '');
  }

  String? _extractOAuthError(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        final desc = decoded['error_description'];
        if (desc is String && desc.trim().isNotEmpty) return desc.trim();
        final err = decoded['error'];
        if (err is String && err.trim().isNotEmpty) return err.trim();
      }
    } on FormatException {
      // Ignore non-JSON error payloads.
    }
    return null;
  }

  Map<String, dynamic> _decodeObject(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // The response body is deliberately omitted from user-facing errors.
    }
    throw const ApiException('پاسخ Cloudflare OAuth قالب معتبری ندارد.');
  }
}

CloudflareOAuthBridge _defaultOAuthBridge() {
  if (kIsWeb) return WebCloudflareOAuthBridge();
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    return MethodChannelCloudflareOAuthBridge();
  }
  return LocalNativeCloudflareOAuthBridge();
}
