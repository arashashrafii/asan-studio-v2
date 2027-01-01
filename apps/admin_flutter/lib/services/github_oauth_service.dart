import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'api_client.dart';
import 'github_oauth_web_stub.dart'
    if (dart.library.js_interop) 'github_oauth_web.dart'
    as gh_web;
import 'host_secret_store.dart';

class GitHubOAuthStatus {
  final bool configured;
  final String? callbackUrl;

  const GitHubOAuthStatus({required this.configured, this.callbackUrl});

  factory GitHubOAuthStatus.fromJson(Map<String, dynamic> json) {
    return GitHubOAuthStatus(
      configured: json['configured'] == true,
      callbackUrl: (json['callbackUrl'] as String?)?.trim(),
    );
  }
}

class GitHubOAuthResult {
  final String accessToken;
  final String username;

  final GitHubTokenPair? tokenPair;

  const GitHubOAuthResult({
    required this.accessToken,
    required this.username,
    this.tokenPair,
  });
}

class GitHubTokenPair {
  final String accessToken;
  final String? refreshToken;
  final DateTime? expiresAt;
  final DateTime? refreshExpiresAt;

  GitHubTokenPair.fromResponse(Map<String, dynamic> body, DateTime now)
    : accessToken = body['access_token'] as String? ?? '',
      refreshToken = body['refresh_token'] as String?,
      expiresAt = _expiry(body['expires_in'], now),
      refreshExpiresAt = _expiry(body['refresh_token_expires_in'], now);

  GitHubTokenPair.fromStorage(Map<String, dynamic> body)
    : accessToken = body['accessToken'] as String,
      refreshToken = body['refreshToken'] as String?,
      expiresAt = DateTime.tryParse(body['expiresAt'] as String? ?? ''),
      refreshExpiresAt = DateTime.tryParse(
        body['refreshExpiresAt'] as String? ?? '',
      );

  static DateTime? _expiry(Object? seconds, DateTime now) =>
      seconds is int ? now.add(Duration(seconds: seconds)) : null;

  String encode() => jsonEncode({
    'accessToken': accessToken,
    'refreshToken': refreshToken,
    'expiresAt': expiresAt?.toIso8601String(),
    'refreshExpiresAt': refreshExpiresAt?.toIso8601String(),
  });
}

abstract interface class GitHubOAuthBridge {
  void prepareAuthorization();
  Future<String?> readPending();
  Future<void> writePending(String value);
  Future<void> deletePending();
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  });
  Future<String?> takePendingCallback();
  Stream<String> get incomingCallbacks;
}

/// Stable, credential-free message for the localized GitHub sign-in UI.
const githubSignInNetworkError =
    'Could not reach GitHub. Check your connection or VPN and try again.';

bool _isDnsLookupFailure(http.ClientException error) {
  final message = error.message.toLowerCase();
  return message.contains('failed host lookup') ||
      message.contains('no address associated with hostname') ||
      message.contains('temporary failure in name resolution');
}

const _ghPendingKey = 'github.oauth.pending';
const _githubDeviceGrantType = 'urn:ietf:params:oauth:grant-type:device_code';
// GitHub App Device Flow uses a public client identifier. Shipping the
// project-owned ID with the app lets downloaded builds sign in without a
// per-user build configuration. A build define remains available for
// maintainers who intentionally use another GitHub App.
const _githubDeviceClientId = String.fromEnvironment(
  'GITHUB_OAUTH_CLIENT_ID',
  defaultValue: 'Iv23lih9AnmofqZlFbup',
);

class GitHubDeviceAuthorization {
  final String verificationUri;
  final String userCode;

  const GitHubDeviceAuthorization({
    required this.verificationUri,
    required this.userCode,
  });
}

typedef GitHubDeviceAuthorizationPrompt = Future<bool> Function(
  GitHubDeviceAuthorization authorization,
);

class MethodChannelGitHubOAuthBridge implements GitHubOAuthBridge {
  static const _channel = MethodChannel('com.asanstudio/github_oauth');
  final HostSecretStore _secrets;
  final StreamController<String> _incomingController =
      StreamController<String>.broadcast();
  bool _handlerBound = false;

  MethodChannelGitHubOAuthBridge({HostSecretStore? secretStore})
    : _secrets = secretStore ?? PlatformHostSecretStore() {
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

  @override
  Future<String?> readPending() => _secrets.readSecret(_ghPendingKey);

  @override
  Future<void> writePending(String value) =>
      _secrets.writeSecret(_ghPendingKey, value);

  @override
  Future<void> deletePending() => _secrets.deleteSecret(_ghPendingKey);

  @override
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  }) async {
    late final String? callback;
    try {
      callback = await _channel
          .invokeMethod<String>('oauth.launch', {'url': authUrl})
          .timeout(const Duration(minutes: 5));
    } on MissingPluginException {
      final launched = await launchUrl(
        Uri.parse(authUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        throw const ApiException(
          'Could not launch browser for GitHub sign-in.',
        );
      }
      throw const ApiException(
        'GitHub sign-in opened in browser. Approve access and return to Asan Studio, or paste the callback link below.',
      );
    } on TimeoutException {
      try {
        await _channel.invokeMethod<void>('oauth.cancel');
      } catch (_) {}
      throw const ApiException(
        'GitHub sign-in did not return automatically. Paste the callback link below or try again.',
      );
    }
    if (callback == null || callback.trim().isEmpty) {
      throw const ApiException(
        'GitHub sign-in closed before returning. If you approved access, paste the callback link below or try again.',
      );
    }
    return callback.trim();
  }

  @override
  Future<String?> takePendingCallback() async {
    try {
      return await _channel.invokeMethod<String>('oauth.takeCallback');
    } on MissingPluginException {
      return null;
    }
  }
}

class LocalNativeGitHubOAuthBridge implements GitHubOAuthBridge {
  final HostSecretStore _secrets;

  LocalNativeGitHubOAuthBridge({HostSecretStore? secretStore})
    : _secrets = secretStore ?? PlatformHostSecretStore();

  @override
  Stream<String> get incomingCallbacks => const Stream.empty();

  @override
  void prepareAuthorization() {}

  @override
  Future<String?> readPending() => _secrets.readSecret(_ghPendingKey);

  @override
  Future<void> writePending(String value) =>
      _secrets.writeSecret(_ghPendingKey, value);

  @override
  Future<void> deletePending() => _secrets.deleteSecret(_ghPendingKey);

  @override
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  }) async {
    final launched = await launchUrl(
      Uri.parse(authUrl),
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      throw const ApiException('Could not open browser for GitHub sign-in.');
    }
    throw const ApiException(
      'GitHub sign-in opened in your browser. After approving access, paste the callback link below.',
    );
  }

  @override
  Future<String?> takePendingCallback() async => null;
}

class WebGitHubOAuthBridge implements GitHubOAuthBridge {
  @override
  Stream<String> get incomingCallbacks => const Stream.empty();

  @override
  void prepareAuthorization() => gh_web.prepareGitHubAuthorization();

  @override
  Future<String?> readPending() =>
      gh_web.readPendingGitHubSecret(_ghPendingKey);

  @override
  Future<void> writePending(String value) =>
      gh_web.writePendingGitHubSecret(_ghPendingKey, value);

  @override
  Future<void> deletePending() =>
      gh_web.deletePendingGitHubSecret(_ghPendingKey);

  @override
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  }) => gh_web.launchGitHubAuthorization(
    authUrl: authUrl,
    expectedState: expectedState,
  );

  @override
  Future<String?> takePendingCallback() async => null;
}

GitHubOAuthBridge _defaultGitHubOAuthBridge() {
  if (kIsWeb) return WebGitHubOAuthBridge();
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    return MethodChannelGitHubOAuthBridge();
  }
  return LocalNativeGitHubOAuthBridge();
}

class GitHubOAuthService {
  final http.Client _http;
  final Uri _baseUri;
  final GitHubOAuthBridge _bridge;
  final String _deviceClientId;
  final Future<void> Function(Duration duration) _wait;
  final DateTime Function() _now;
  GitHubOAuthStatus? _lastStatus;
  Completer<void>? _deviceFlowCancellation;

  GitHubOAuthService({
    http.Client? httpClient,
    Uri? baseUri,
    GitHubOAuthBridge? bridge,
    String? deviceClientId,
    Future<void> Function(Duration duration)? wait,
    DateTime Function()? now,
  }) : _http = httpClient ?? http.Client(),
       _baseUri = baseUri ?? Uri.base,
       _bridge = bridge ?? _defaultGitHubOAuthBridge(),
       _deviceClientId = deviceClientId ?? _githubDeviceClientId,
       _wait = wait ?? Future<void>.delayed,
       _now = now ?? DateTime.now;

  Uri _endpoint(String path) => _baseUri.resolve(path);

  bool get _usesDeviceFlow => kIsWeb || _baseUri.scheme == 'file';

  bool get _deviceFlowConfigured =>
      _deviceClientId.isNotEmpty &&
      (!kIsWeb ||
          const {'localhost', '127.0.0.1', '::1'}.contains(_baseUri.host));

  Uri _deviceEndpoint(String path) => kIsWeb
      ? _endpoint('/api/github-device$path')
      : Uri.https('github.com', path);

  Stream<String> get incomingCallbacks => _bridge.incomingCallbacks;

  Future<GitHubOAuthStatus> getStatus() async {
    if (_usesDeviceFlow) {
      final status = GitHubOAuthStatus(configured: _deviceFlowConfigured);
      _lastStatus = status;
      return status;
    }
    try {
      final resp = await _http
          .get(
            _endpoint('/api/github-oauth/status'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 10));
      if (resp.statusCode >= 200 && resp.statusCode < 300) {
        final decoded = jsonDecode(utf8.decode(resp.bodyBytes));
        if (decoded is Map<String, dynamic>) {
          final status = GitHubOAuthStatus.fromJson(decoded);
          _lastStatus = status;
          return status;
        }
      }
    } catch (_) {}
    return const GitHubOAuthStatus(configured: false);
  }

  Future<bool> hasPendingAuthorization() async {
    final pending = await _bridge.readPending();
    return pending != null && pending.trim().isNotEmpty;
  }

  Future<void> cancelPendingAuthorization() async {
    final cancellation = _deviceFlowCancellation;
    if (cancellation != null && !cancellation.isCompleted) {
      cancellation.complete();
    }
    await _bridge.deletePending();
    if (kIsWeb) {
      gh_web.cancelGitHubAuthorization();
    }
  }

  Future<GitHubOAuthResult> connect({
    GitHubDeviceAuthorizationPrompt? onDeviceAuthorization,
  }) async {
    if (_usesDeviceFlow) {
      return _connectWithDeviceFlow(onDeviceAuthorization);
    }
    if (_lastStatus != null && !_lastStatus!.configured) {
      final fresh = await getStatus();
      if (!fresh.configured) {
        final cb = (fresh.callbackUrl ?? '').trim();
        throw ApiException(
          cb.isNotEmpty
              ? 'GitHub OAuth is not configured on the server yet. Set GITHUB_OAUTH_CLIENT_ID and GITHUB_OAUTH_CLIENT_SECRET with callback URL: $cb'
              : 'GitHub OAuth is not configured on the server yet. Set GITHUB_OAUTH_CLIENT_ID and GITHUB_OAUTH_CLIENT_SECRET.',
          statusCode: 501,
        );
      }
    }
    // Open blank popup synchronously during user click gesture on Web.
    _bridge.prepareAuthorization();
    final platform = kIsWeb ? 'web' : 'mobile';
    final urlResp = await _http
        .get(
          _endpoint('/api/github-oauth/url?platform=$platform'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 15));
    final urlBody = jsonDecode(utf8.decode(urlResp.bodyBytes));
    if (urlResp.statusCode < 200 || urlResp.statusCode >= 300) {
      if (kIsWeb) gh_web.cancelGitHubAuthorization();
      if (urlResp.statusCode == 501 && urlBody is Map<String, dynamic>) {
        _lastStatus = GitHubOAuthStatus(
          configured: false,
          callbackUrl: (urlBody['callbackUrl'] as String?)?.trim(),
        );
      }
      final err = urlBody is Map<String, dynamic>
          ? (urlBody['error'] as String?)
          : null;
      throw ApiException(
        err ?? 'GitHub OAuth is not available (HTTP ${urlResp.statusCode}).',
        statusCode: urlResp.statusCode,
      );
    }
    if (urlBody is! Map<String, dynamic>) {
      if (kIsWeb) gh_web.cancelGitHubAuthorization();
      throw const ApiException('Invalid GitHub OAuth URL response.');
    }
    final authUrl = (urlBody['url'] as String? ?? '').trim();
    final state = (urlBody['state'] as String? ?? '').trim();
    if (authUrl.isEmpty || state.isEmpty) {
      if (kIsWeb) gh_web.cancelGitHubAuthorization();
      throw const ApiException('Incomplete GitHub OAuth authorization URL.');
    }

    await _bridge.writePending(jsonEncode({'state': state}));

    // Preserve pending state if launchAuthorization does not immediately return
    // a callback so mobile users can complete via deep link or manual paste.
    final rawCallback = await _bridge.launchAuthorization(
      authUrl: authUrl,
      expectedState: state,
    );
    return _completeWithCallbackAndState(rawCallback, state);
  }

  Future<GitHubTokenPair> refreshDeviceToken(String refreshToken) async {
    if (!_deviceFlowConfigured) {
      throw const ApiException(
        'GitHub sign-in configuration changed. Sign in again.',
      );
    }
    final response = await _http
        .post(
          _deviceEndpoint('/login/oauth/access_token'),
          headers: const {'Accept': 'application/json'},
          body: {
            'client_id': _deviceClientId,
            'grant_type': 'refresh_token',
            'refresh_token': refreshToken,
          },
        )
        .timeout(const Duration(seconds: 15));
    final body = _decodeOAuthJson(response);
    final pair = GitHubTokenPair.fromResponse(body, _now());
    if (response.statusCode != 200 ||
        pair.accessToken.isEmpty ||
        (pair.refreshToken ?? '').isEmpty ||
        pair.expiresAt == null) {
      throw const ApiException('Could not renew GitHub access. Sign in again.');
    }
    return pair;
  }

  Future<GitHubOAuthResult> _connectWithDeviceFlow(
    GitHubDeviceAuthorizationPrompt? prompt,
  ) async {
    if (_deviceFlowCancellation != null) {
      throw const ApiException('GitHub sign-in is already in progress.');
    }
    if (!_deviceFlowConfigured) {
      throw const ApiException(
        'GitHub Device Flow is unavailable in this build. Use an official Asan Studio build or configure a public GITHUB_OAUTH_CLIENT_ID for a custom build.',
      );
    }
    if (prompt == null) {
      throw const ApiException(
        'GitHub sign-in needs a screen to show the GitHub verification code.',
      );
    }

    final cancellation = Completer<void>();
    _deviceFlowCancellation = cancellation;
    try {
      final codeResponse = await _http
          .post(
            _deviceEndpoint('/login/device/code'),
            headers: const {
              'Accept': 'application/json',
              'Content-Type': 'application/x-www-form-urlencoded',
            },
            body: Uri(
              queryParameters: {
                'client_id': _deviceClientId,
                // GitHub Apps do not use classic OAuth scopes to grant repo
                // access. Their access comes from App permissions and account
                // installation selection. `offline_access` requests the
                // refresh-token pair supported by GitHub App user tokens.
                'scope': 'offline_access',
              },
            ).query,
          )
          .timeout(const Duration(seconds: 15));
      _throwIfDeviceFlowCancelled(cancellation);
      final codeBody = _decodeOAuthJson(codeResponse);
      final codeError = (codeBody['error'] as String? ?? '').trim();
      if (codeError == 'device_flow_disabled') {
        throw const ApiException(
          'GitHub Device Flow is disabled for this OAuth App. Enable it in the app settings and try again.',
        );
      }
      if (codeResponse.statusCode < 200 || codeResponse.statusCode >= 300) {
        _throwForDeviceFlowError(codeResponse.statusCode, codeBody);
      }
      final deviceCode = (codeBody['device_code'] as String? ?? '').trim();
      final userCode = (codeBody['user_code'] as String? ?? '').trim();
      final verificationUri = (codeBody['verification_uri'] as String? ?? '')
          .trim();
      final expiresIn = codeBody['expires_in'];
      final intervalValue = codeBody['interval'];
      if (deviceCode.isEmpty || userCode.isEmpty || verificationUri.isEmpty) {
        throw const ApiException(
          'GitHub returned an incomplete device authorization response.',
        );
      }
      final parsedVerificationUri = Uri.tryParse(verificationUri);
      if (parsedVerificationUri == null ||
          parsedVerificationUri.scheme != 'https' ||
          parsedVerificationUri.host != 'github.com') {
        throw const ApiException(
          'GitHub returned an invalid device verification URL.',
        );
      }
      final lifetime = expiresIn is num ? expiresIn.toInt() : 900;
      var interval = intervalValue is num ? intervalValue.toInt() : 5;
      if (lifetime <= 0 || interval <= 0) {
        throw const ApiException(
          'GitHub returned invalid device authorization timing.',
        );
      }
      // GitHub's expiry countdown starts with the device-code response, not
      // after the user has opened the verification page.
      final expiresAt = _now().add(Duration(seconds: lifetime));

      final approved = await prompt(
        GitHubDeviceAuthorization(
          verificationUri: verificationUri,
          userCode: userCode,
        ),
      );
      _throwIfDeviceFlowCancelled(cancellation);
      if (!approved) {
        throw const ApiException('GitHub sign-in was cancelled.');
      }

      var consecutiveDnsFailures = 0;
      while (_now().isBefore(expiresAt)) {
        await _waitForDeviceInterval(Duration(seconds: interval), cancellation);
        if (!_now().isBefore(expiresAt)) break;
        late final http.Response tokenResponse;
        try {
          tokenResponse = await _http
              .post(
                _deviceEndpoint('/login/oauth/access_token'),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/x-www-form-urlencoded',
                },
                body: Uri(
                  queryParameters: {
                    'client_id': _deviceClientId,
                    'device_code': deviceCode,
                    'grant_type': _githubDeviceGrantType,
                  },
                ).query,
              )
              .timeout(const Duration(seconds: 15));
          consecutiveDnsFailures = 0;
        } on http.ClientException catch (error) {
          _throwIfDeviceFlowCancelled(cancellation);
          // DNS lookup failed before the token request was sent. Preserve the
          // approved device code and poll again at the server's interval.
          // Do not replay an ambiguous response timeout or TLS failure.
          if (!_isDnsLookupFailure(error) || ++consecutiveDnsFailures >= 4) {
            throw const ApiException(githubSignInNetworkError);
          }
          continue;
        }
        _throwIfDeviceFlowCancelled(cancellation);
        final tokenBody = _decodeOAuthJson(tokenResponse);
        final accessToken = (tokenBody['access_token'] as String? ?? '').trim();
        if (tokenResponse.statusCode >= 200 &&
            tokenResponse.statusCode < 300 &&
            accessToken.isNotEmpty) {
          final userResponse = await _http
              .get(
                Uri.https('api.github.com', '/user'),
                headers: {
                  'Accept': 'application/vnd.github+json',
                  'Authorization': 'Bearer $accessToken',
                  'X-GitHub-Api-Version': '2022-11-28',
                },
              )
              .timeout(const Duration(seconds: 15));
          _throwIfDeviceFlowCancelled(cancellation);
          final userBody = _decodeOAuthJson(userResponse);
          if (userResponse.statusCode < 200 || userResponse.statusCode >= 300) {
            throw ApiException(
              'Could not verify the GitHub account (HTTP ${userResponse.statusCode}).',
              statusCode: userResponse.statusCode,
            );
          }
          final username = (userBody['login'] as String? ?? '').trim();
          if (username.isEmpty) {
            throw const ApiException(
              'GitHub sign-in succeeded but did not return an account name.',
            );
          }
          _throwIfDeviceFlowCancelled(cancellation);
          return GitHubOAuthResult(
            accessToken: accessToken,
            username: username,
            tokenPair: GitHubTokenPair.fromResponse(tokenBody, _now()),
          );
        }

        final error = (tokenBody['error'] as String? ?? '').trim();
        switch (error) {
          case 'authorization_pending':
            break;
          case 'slow_down':
            final serverInterval = tokenBody['interval'];
            interval = math.max(
              interval + 5,
              serverInterval is num ? serverInterval.toInt() : 0,
            );
            break;
          case 'access_denied':
            throw const ApiException(
              'GitHub access was denied or cancelled. You can try signing in again.',
            );
          case 'expired_token':
          case 'token_expired':
            throw const ApiException(
              'GitHub device code expired. Start sign-in again to get a new code.',
            );
          case 'device_flow_disabled':
            throw const ApiException(
              'GitHub Device Flow is disabled for this OAuth App. Enable it in the app settings and try again.',
            );
          default:
            if (tokenResponse.statusCode < 200 ||
                tokenResponse.statusCode >= 300) {
              _throwForDeviceFlowError(tokenResponse.statusCode, tokenBody);
            }
            throw const ApiException('GitHub device sign-in failed.');
        }
      }
      throw const ApiException(
        'GitHub device code expired. Start sign-in again to get a new code.',
      );
    } on http.ClientException {
      _throwIfDeviceFlowCancelled(cancellation);
      throw const ApiException(githubSignInNetworkError);
    } on TimeoutException {
      _throwIfDeviceFlowCancelled(cancellation);
      throw const ApiException(githubSignInNetworkError);
    } finally {
      if (identical(_deviceFlowCancellation, cancellation)) {
        _deviceFlowCancellation = null;
      }
    }
  }

  Future<void> _waitForDeviceInterval(
    Duration interval,
    Completer<void> cancellation,
  ) async {
    final completed = await Future.any<bool>([
      _wait(interval).then((_) => false),
      cancellation.future.then((_) => true),
    ]);
    if (completed) {
      throw const ApiException('GitHub sign-in was cancelled.');
    }
  }

  void _throwIfDeviceFlowCancelled(Completer<void> cancellation) {
    if (cancellation.isCompleted) {
      throw const ApiException('GitHub sign-in was cancelled.');
    }
  }

  Map<String, dynamic> _decodeOAuthJson(http.Response response) {
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on Object {
      // The caller reports a generic protocol error without logging response data.
    }
    throw const ApiException('GitHub returned an invalid OAuth response.');
  }

  Never _throwForDeviceFlowError(int statusCode, Map<String, dynamic> body) {
    if (statusCode < 200 || statusCode >= 300) {
      throw ApiException(
        'GitHub OAuth request failed (HTTP $statusCode).',
        statusCode: statusCode,
      );
    }
    throw StateError('Expected an unsuccessful HTTP status.');
  }

  Future<GitHubOAuthResult> connectWithPopup() => connect();

  Future<GitHubOAuthResult?> completePendingAuthorization() async {
    final pending = await _bridge.readPending();
    if (pending == null || pending.trim().isEmpty) return null;
    final callback = await _bridge.takePendingCallback();
    if (callback == null || callback.trim().isEmpty) return null;
    final state = _extractExpectedState(pending);
    return _completeWithCallbackAndState(callback, state);
  }

  Future<GitHubOAuthResult> completeAuthorizationWithCallback(
    String rawCallbackOrCode,
  ) async {
    final pending = await _bridge.readPending();
    if (pending == null || pending.trim().isEmpty) {
      throw const ApiException(
        'No pending GitHub sign-in found. Click Sign in to GitHub first.',
      );
    }
    final expectedState = _extractExpectedState(pending);
    return _completeWithCallbackAndState(
      rawCallbackOrCode.trim(),
      expectedState,
    );
  }

  String _extractExpectedState(String pendingJson) {
    try {
      final decoded = jsonDecode(pendingJson);
      if (decoded is Map<String, dynamic>) {
        final state = (decoded['state'] as String? ?? '').trim();
        if (state.isNotEmpty) return state;
      }
    } catch (_) {}
    throw const ApiException('Invalid pending GitHub OAuth state.');
  }

  Future<GitHubOAuthResult> _completeWithCallbackAndState(
    String rawCallback,
    String expectedState,
  ) async {
    String sessionCode = '';
    String callbackState = expectedState;
    String? providerError;

    final trimmed = rawCallback.trim();
    if (trimmed.isEmpty) {
      throw const ApiException('Empty GitHub callback link.');
    }

    final parsed = Uri.tryParse(trimmed);
    if (parsed != null &&
        (parsed.hasScheme || parsed.queryParameters.isNotEmpty)) {
      if (parsed.hasScheme &&
          parsed.scheme.toLowerCase() == 'asanstudio' &&
          (parsed.host.toLowerCase() != 'github-oauth' ||
              (parsed.path != '/callback' && parsed.path != '/callback/'))) {
        await _bridge.deletePending();
        throw const ApiException('Invalid GitHub OAuth callback URL.');
      }
      final params = parsed.queryParameters;
      final incomingState = (params['state'] ?? '').trim();
      if (incomingState.isNotEmpty && incomingState != expectedState) {
        await _bridge.deletePending();
        throw const ApiException(
          'GitHub OAuth state mismatch. Please try again.',
        );
      }
      if (incomingState.isNotEmpty) {
        callbackState = incomingState;
      }
      providerError = (params['error'] ?? params['error_description'])?.trim();
      sessionCode = (params['sessionCode'] ?? params['code'] ?? '').trim();
    } else {
      // Allow pasting bare sessionCode directly if user copied just the code.
      sessionCode = trimmed;
    }

    if (providerError != null && providerError.isNotEmpty) {
      await _bridge.deletePending();
      throw ApiException(providerError);
    }
    if (sessionCode.isEmpty) {
      throw const ApiException(
        'Callback does not contain a GitHub authorization session code.',
      );
    }

    final exchangeResp = await _http
        .post(
          _endpoint('/api/github-oauth/exchange'),
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'sessionCode': sessionCode,
            'state': callbackState,
          }),
        )
        .timeout(const Duration(seconds: 20));
    final exchangeBody = jsonDecode(utf8.decode(exchangeResp.bodyBytes));
    if (exchangeResp.statusCode < 200 || exchangeResp.statusCode >= 300) {
      await _bridge.deletePending();
      final err = exchangeBody is Map<String, dynamic>
          ? (exchangeBody['error'] as String?)
          : null;
      throw ApiException(
        err ?? 'Failed to complete GitHub sign-in.',
        statusCode: exchangeResp.statusCode,
      );
    }
    if (exchangeBody is! Map<String, dynamic>) {
      await _bridge.deletePending();
      throw const ApiException('Invalid GitHub OAuth exchange response.');
    }
    final accessToken = (exchangeBody['accessToken'] as String? ?? '').trim();
    final username = (exchangeBody['username'] as String? ?? '').trim();
    if (accessToken.isEmpty || username.isEmpty) {
      await _bridge.deletePending();
      throw const ApiException(
        'GitHub OAuth succeeded without returning an account token.',
      );
    }
    await _bridge.deletePending();
    return GitHubOAuthResult(accessToken: accessToken, username: username);
  }
}
