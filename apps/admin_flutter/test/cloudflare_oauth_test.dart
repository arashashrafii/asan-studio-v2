import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:asan_studio/services/cloudflare_oauth.dart';
import 'package:asan_studio/services/host_secret_store.dart';

class _OAuthBridge implements CloudflareOAuthBridge {
  final Map<String, String> secrets = {};
  Uri? authorizationUri;
  String? callback;
  bool mismatchState = false;
  bool callbackAddsTrailingSlash = false;
  bool failLaunchWithoutCallback = false;

  @override
  void prepareAuthorization() {}

  @override
  Future<String?> readSecret(String key) async => secrets[key];

  @override
  Future<void> writeSecret(String key, String value) async {
    secrets[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    secrets.remove(key);
  }

  @override
  Future<String> launchAuthorization(String url) async {
    authorizationUri = Uri.parse(url);
    if (failLaunchWithoutCallback) {
      throw StateError('popup closed before callback');
    }
    final params = authorizationUri!.queryParameters;
    var callbackUri = Uri.parse(params['redirect_uri']!).replace(
      queryParameters: {
        'code': 'one-time-code',
        'state': mismatchState ? 'wrong-state' : params['state']!,
      },
    );
    if (callbackAddsTrailingSlash) {
      callbackUri = callbackUri.replace(path: '${callbackUri.path}/');
    }
    callback = callbackUri.toString();
    return callback!;
  }

  @override
  Stream<String> get incomingCallbacks => const Stream.empty();

  @override
  Future<String?> takePendingCallback() async {
    final value = callback;
    callback = null;
    return value;
  }
}

class _OAuthHttpClient extends http.BaseClient {
  final List<http.Request> requests = [];
  int refreshCount = 0;
  bool blockDirectWithCors = false;

  Map<String, String> _formFields(http.Request request) =>
      Uri.splitQueryString(request.body);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final streamedRequest = request as http.Request;
    requests.add(streamedRequest);
    final uri = streamedRequest.url;
    if (blockDirectWithCors && uri.host == 'dash.cloudflare.com') {
      throw http.ClientException('XMLHttpRequest error.', uri);
    }
    if ((uri.path.endsWith('/oauth2/token') ||
            uri.path.endsWith('/api/cloudflare-oauth/token')) &&
        _formFields(streamedRequest)['grant_type'] == 'authorization_code') {
      return _jsonResponse({
        'access_token': 'access-1',
        'refresh_token': 'refresh-1',
        'expires_in': 3600,
      });
    }
    if (uri.path.endsWith('/oauth2/token') &&
        _formFields(streamedRequest)['grant_type'] == 'refresh_token') {
      refreshCount++;
      return _jsonResponse({
        'access_token': 'access-2',
        'refresh_token': 'refresh-2',
        'expires_in': 3600,
      });
    }
    if (uri.path.endsWith('/oauth2/revoke')) {
      return _jsonResponse({});
    }
    throw StateError('Unexpected OAuth request: ${request.method} $uri');
  }

  http.StreamedResponse _jsonResponse(Object body) {
    return http.StreamedResponse(
      Stream.value(utf8.encode(jsonEncode(body))),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  test('uses authorization code PKCE and refreshes persisted tokens', () async {
    final bridge = _OAuthBridge();
    final httpClient = _OAuthHttpClient();
    var now = DateTime.utc(2026, 11, 23);
    final auth = CloudflareOAuthSession(
      clientId: 'public-client-id',
      redirectUri: 'https://publish.example.com/oauth/callback',
      bridge: bridge,
      httpClient: httpClient,
      now: () => now,
    );

    await auth.connect();
    final authorization = bridge.authorizationUri!;
    expect(authorization.origin, 'https://dash.cloudflare.com');
    expect(authorization.path, '/oauth2/auth');
    expect(authorization.queryParameters['response_type'], 'code');
    expect(authorization.queryParameters['code_challenge_method'], 'S256');
    expect(
      authorization.queryParameters['scope']!.split(' '),
      containsAll([
        'account-settings.read',
        'page.read',
        'page.write',
        'offline_access',
      ]),
    );

    final exchange = httpClient.requests.first;
    final exchangeFields = Uri.splitQueryString(exchange.body);
    final verifier = exchangeFields['code_verifier']!;
    final expectedChallenge = base64Url
        .encode(sha256.convert(utf8.encode(verifier)).bytes)
        .replaceAll('=', '');
    expect(authorization.queryParameters['code_challenge'], expectedChallenge);
    expect(exchangeFields, isNot(contains('client_secret')));
    expect(await auth.accessToken(), 'access-1');

    now = now.add(const Duration(hours: 2));
    expect(await auth.accessToken(), 'access-2');
    expect(httpClient.refreshCount, 1);
    expect(
      jsonDecode(bridge.secrets['cloudflare.oauth.session']!)['refresh_token'],
      'refresh-2',
    );

    await auth.disconnect();
    expect(bridge.secrets, isEmpty);
    expect(httpClient.requests.last.url.path, '/oauth2/revoke');
    expect(
      Uri.splitQueryString(httpClient.requests.last.body)['token'],
      'refresh-2',
    );
  });

  test('rejects callback state mismatch and clears pending verifier', () async {
    final bridge = _OAuthBridge()..mismatchState = true;
    final auth = CloudflareOAuthSession(
      clientId: 'public-client-id',
      redirectUri: 'https://publish.example.com/oauth/callback',
      bridge: bridge,
      httpClient: _OAuthHttpClient(),
    );

    await expectLater(auth.connect(), throwsA(isA<Exception>()));
    expect(bridge.secrets, isEmpty);
  });

  test('accepts the slash Cloudflare Pages adds to callback routes', () async {
    final bridge = _OAuthBridge()..callbackAddsTrailingSlash = true;
    final auth = CloudflareOAuthSession(
      clientId: 'public-client-id',
      redirectUri: 'https://publish.example.com/oauth/callback',
      bridge: bridge,
      httpClient: _OAuthHttpClient(),
    );

    await auth.connect();

    expect(await auth.accessToken(), 'access-1');
  });

  test('requires a valid registered HTTPS redirect and OAuth client ID', () {
    expect(
      CloudflareOAuthSession(
        clientId: '',
        redirectUri: 'https://publish.example.com/oauth/callback',
        bridge: _OAuthBridge(),
      ).configured,
      isFalse,
    );
    expect(
      CloudflareOAuthSession(
        clientId: 'public-client-id',
        redirectUri: 'com.example://oauth/callback',
        bridge: _OAuthBridge(),
      ).configured,
      isFalse,
    );
  });

  test(
    'preserves pending PKCE state when callback fails and completes via fallback URL',
    () async {
      final bridge = _OAuthBridge()..failLaunchWithoutCallback = true;
      final httpClient = _OAuthHttpClient();
      final auth = CloudflareOAuthSession(
        clientId: 'public-client-id',
        redirectUri: 'https://publish.example.com/oauth/callback',
        bridge: bridge,
        httpClient: httpClient,
      );

      await expectLater(auth.connect(), throwsA(isA<StateError>()));
      expect(await auth.hasPendingAuthorization(), isTrue);

      final state = bridge.authorizationUri!.queryParameters['state']!;
      await auth.completeAuthorizationWithCallback(
        'https://publish.example.com/oauth/callback/?code=manual-code&state=$state',
      );
      expect(await auth.hasPendingAuthorization(), isFalse);
      expect(await auth.accessToken(), 'access-1');
    },
  );

  test(
    'falls back to same-origin OAuth relay when browser CORS blocks direct token endpoint',
    () async {
      final bridge = _OAuthBridge();
      final httpClient = _OAuthHttpClient()..blockDirectWithCors = true;
      final auth = CloudflareOAuthSession(
        clientId: 'public-client-id',
        redirectUri: 'https://publish.example.com/oauth/callback',
        bridge: bridge,
        httpClient: httpClient,
        allowWebRelayFallback: true,
        resolveRelayUri: (path) => Uri.parse('http://localhost:3000$path'),
      );

      await auth.connect();
      expect(await auth.accessToken(), 'access-1');
      expect(httpClient.requests.map((r) => r.url.toString()), [
        'https://dash.cloudflare.com/oauth2/token',
        'http://localhost:3000/api/cloudflare-oauth/token',
      ]);
    },
  );

  test(
    'supports domain-independent Cloudflare API token session without OAuth config',
    () async {
      final bridge = _OAuthBridge();
      final httpClient = _OAuthHttpClient();
      final auth = CloudflareOAuthSession(
        clientId: '',
        redirectUri: '',
        bridge: bridge,
        httpClient: httpClient,
      );

      expect(auth.configured, isFalse);
      expect(auth.authMode, isNull);

      await auth.setApiToken('cf-api-token-123');
      expect(auth.authMode, 'api_token');
      expect(await auth.accessToken(), 'cf-api-token-123');

      await auth.disconnect();
      expect(auth.authMode, isNull);
      expect(await auth.accessToken(), isNull);
      expect(bridge.secrets, isEmpty);
      expect(httpClient.requests, isEmpty);
    },
  );

  test(
    'routes iOS to MethodChannelCloudflareOAuthBridge, delivers oauth.onCallback, and uses native Keychain store',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      const channel = MethodChannel('com.asanstudio/cloudflare_oauth');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final calls = <MethodCall>[];
      final nativeSecrets = <String, String>{};

      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        final args = call.arguments as Map? ?? const {};
        switch (call.method) {
          case 'secure.write':
            nativeSecrets[args['key'] as String] = args['value'] as String;
            return null;
          case 'secure.read':
            return nativeSecrets[args['key'] as String];
          case 'secure.delete':
            nativeSecrets.remove(args['key'] as String);
            return null;
          default:
            return null;
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      final session = CloudflareOAuthSession();
      expect(session.bridge, isA<MethodChannelCloudflareOAuthBridge>());

      final callbacks = <String>[];
      final sub = session.incomingCallbacks.listen(callbacks.add);
      addTearDown(sub.cancel);

      final encodedCall = const StandardMethodCodec().encodeMethodCall(
        const MethodCall(
          'oauth.onCallback',
          'https://asan-studio.raynab.ir/oauth/callback?code=c1&state=s1',
        ),
      );
      await messenger.handlePlatformMessage(
        channel.name,
        encodedCall,
        (_) {},
      );
      expect(callbacks, [
        'https://asan-studio.raynab.ir/oauth/callback?code=c1&state=s1',
      ]);

      final secretStore = PlatformHostSecretStore();
      await secretStore.writeSecret('github.pages.token', 'ghp_ios_secret');
      expect(await secretStore.readSecret('github.pages.token'), 'ghp_ios_secret');
      await secretStore.deleteSecret('github.pages.token');
      expect(await secretStore.readSecret('github.pages.token'), isNull);
      expect(
        calls.map((c) => c.method),
        ['secure.write', 'secure.read', 'secure.delete', 'secure.read'],
      );
    },
  );
}
