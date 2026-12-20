import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/cloudflare_auth.dart';

const _apiPrefix = kIsWeb ? '/api/cloudflare-pages' : '/client/v4';

class _FakeCloudflareAuth implements CloudflareAuth {
  String? token;
  String? mode;
  final Map<String, String> preferences = {};

  @override
  String? get authMode => mode;

  @override
  Future<String?> accessToken() async => token;

  @override
  Future<void> clearLocalSession() async {
    token = null;
    mode = null;
    preferences.clear();
  }

  @override
  Future<void> setApiToken(String value) async {
    mode = 'api_token';
    token = value;
  }

  @override
  Future<void> disconnect() async => clearLocalSession();

  @override
  Future<String?> readPreference(String key) async => preferences[key];

  @override
  Future<void> writePreference(String key, String value) async {
    preferences[key] = value;
  }
}

class _CloudflareMockClient extends http.BaseClient {
  final List<String> calls = [];
  final List<String?> authorizationHeaders = [];
  bool failProjectCreation = false;
  bool failAccounts = false;
  bool splitOnTimeout = false;
  int publicStatus = 200;
  final uploadBatchSizes = <int>[];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request.method == 'HEAD' && request.url.host == 'demo-site-live.pages.dev') {
      return http.StreamedResponse(const Stream.empty(), publicStatus);
    }
    expect(
      request.url.origin,
      kIsWeb ? Uri.base.origin : 'https://api.cloudflare.com',
    );
    final path = request.url.path;
    calls.add('${request.method} $path');
    authorizationHeaders.add(request.headers['Authorization']);
    if (failAccounts && path == '$_apiPrefix/accounts') {
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode({
          'success': false,
          'errors': [{'code': 10000, 'message': 'Authentication error'}],
        }))),
        401,
      );
    }
    Object result;
    if (path == '$_apiPrefix/user/tokens/verify') {
      result = {'status': 'active'};
    } else if (path == '$_apiPrefix/accounts') {
      result = [
        {'id': 'account-1', 'name': 'Test account'},
      ];
    } else if (path.endsWith('/pages/projects') && request.method == 'GET') {
      expect(request.url.query, isEmpty);
      result = [
        {'name': 'demo-site', 'production_branch': 'main', 'subdomain': 'demo-site-live.pages.dev'},
      ];
    } else if (path.endsWith('/pages/projects') &&
        request.method == 'POST' &&
        failProjectCreation) {
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode({
          'success': false,
          'errors': [{'code': 8000000, 'message': 'An unknown error occurred.'}],
        }))),
        500,
      );
    } else if (path.endsWith('/pages/projects/demo-site') &&
        request.method == 'GET') {
      result = {'name': 'demo-site', 'production_branch': 'main'};
    } else if (path.endsWith('/pages/projects/demo-site/upload-token')) {
      result = {'jwt': 'short-lived-upload-jwt'};
    } else if (path == '$_apiPrefix/pages/assets/check-missing') {
      final body =
          jsonDecode((request as http.Request).body) as Map<String, dynamic>;
      result = body['hashes'];
    } else if (path == '$_apiPrefix/pages/assets/upload') {
      final batch = jsonDecode((request as http.Request).body) as List;
      uploadBatchSizes.add(batch.length);
      for (final asset in batch.cast<Map<String, dynamic>>()) {
        expect(asset['key'], matches(r'^[0-9a-f]{32}$'));
      }
      if (splitOnTimeout && batch.length > 1) {
        return http.StreamedResponse(Stream.value(utf8.encode('{}')), 504);
      }
      result = {};
    } else if (path == '$_apiPrefix/pages/assets/upsert-hashes') {
      result = {};
    } else if (path.endsWith('/pages/projects/demo-site/deployments')) {
      result = {
        'url': 'https://build-id.demo-site-live.pages.dev',
        'created_on': '2026-11-23T12:00:00Z',
        'latest_stage': {'name': 'deploy', 'status': 'success'},
      };
    } else {
      throw StateError(
        'Unexpected Cloudflare request: ${request.method} $path',
      );
    }

    final payload = jsonEncode({'success': true, 'result': result});
    return http.StreamedResponse(
      Stream.value(utf8.encode(payload)),
      200,
      headers: {'content-type': 'application/json'},
    );
  }
}

void main() {
  test('project creation errors include the operation and provider codes', () async {
    final api = StudioApiClient(
      httpClient: _CloudflareMockClient()..failProjectCreation = true,
      cloudflareAuth: _FakeCloudflareAuth(),
    );
    await api.connectCloudflareWithToken('cf-token-abc');

    await expectLater(
      api.createCloudflareProject('demo-site'),
      throwsA(isA<ApiException>()
          .having((error) => error.statusCode, 'status', 500)
          .having((error) => error.message, 'message',
              contains('ساخت پروژه ناموفق بود (HTTP 500, Cloudflare 8000000)'))),
    );
  });

  test(
    'connects, lists accounts and projects, uploads assets, and deploys',
    () async {
      final client = _CloudflareMockClient();
      final auth = _FakeCloudflareAuth();
      final api = StudioApiClient(httpClient: client, cloudflareAuth: auth);
      await api.connectCloudflareWithToken('cf-token-abc');
      final status = await api.getCloudflareStatus();
      expect(status.authenticated, isTrue);
      expect(status.accountId, 'account-1');

      final projects = await api.getCloudflareProjects();
      expect(projects.single.name, 'demo-site');
      await api.selectCloudflareProject('demo-site');
      api.setCloudflareBuildFiles({
        'index.html': Uint8List.fromList(utf8.encode('<h1>Hello</h1>')),
        'assets/site.css': Uint8List.fromList(utf8.encode('body{}')),
      });

      final progressMessages = <String>[];
      final result = await api.publishCloudflare(
        'production',
        onProgress: progressMessages.add,
      );
      expect(result.url, 'https://demo-site-live.pages.dev');
      expect(result.verified, isTrue);
      expect(result.projectName, 'demo-site');
      expect((await api.findCloudflareProject('demo-site'))?.name, 'demo-site');
      expect(client.calls, contains('POST $_apiPrefix/pages/assets/upload'));
      expect(
        client.calls,
        contains('POST $_apiPrefix/pages/assets/upsert-hashes'),
      );
      expect(
        client.calls,
        contains(
          'POST $_apiPrefix/accounts/account-1/pages/projects/demo-site/deployments',
        ),
      );
      expect(
        client.authorizationHeaders,
        contains('Bearer cf-token-abc'),
      );
      expect(
        client.authorizationHeaders,
        contains('Bearer short-lived-upload-jwt'),
      );
      expect(progressMessages, contains('بارگذاری فایل‌ها: 100٪'));

      final restoredApi = StudioApiClient(
        httpClient: client,
        cloudflareAuth: auth,
      );
      final restoredStatus = await restoredApi.getCloudflareStatus();
      expect(restoredStatus.accountId, 'account-1');
      await restoredApi.getCloudflareProjects();
      expect(
        (await restoredApi.getCloudflareStatus()).projectName,
        'demo-site',
      );

      await restoredApi.disconnectCloudflare();
      expect((await restoredApi.getCloudflareStatus()).authenticated, isFalse);
    },
  );

  test('splits a timed-out batch and caps regular batches by file count', () async {
    final client = _CloudflareMockClient()..splitOnTimeout = true;
    final api = StudioApiClient(httpClient: client, cloudflareAuth: _FakeCloudflareAuth());
    await api.connectCloudflareWithToken('cf-token-abc');
    await api.getCloudflareProjects();
    await api.selectCloudflareProject('demo-site');
    api.setCloudflareBuildFiles({
      for (var index = 0; index < 33; index++)
        'asset-$index.txt': Uint8List.fromList([index]),
    });

    final result = await api.publishCloudflare('production');

    expect(client.uploadBatchSizes.first, 32);
    expect(client.uploadBatchSizes, contains(16));
    expect(client.uploadBatchSizes.where((size) => size == 1), hasLength(33));
    expect(result.uploadedFiles, 33);
    expect(result.url, 'https://demo-site-live.pages.dev');
  });

  test('deployment success does not verify a public URL returning 500', () async {
    final client = _CloudflareMockClient()..publicStatus = 500;
    final api = StudioApiClient(httpClient: client, cloudflareAuth: _FakeCloudflareAuth());
    await api.connectCloudflareWithToken('cf-token-abc');
    await api.getCloudflareProjects();
    await api.selectCloudflareProject('demo-site');
    api.setCloudflareBuildFiles({'index.html': Uint8List.fromList([1])});
    final result = await api.publishCloudflare('production');
    expect(result.verified, isFalse);
    expect(result.url, 'https://demo-site-live.pages.dev');
  });

  test('rejects unsafe output paths before making an upload request', () async {
    final client = _CloudflareMockClient();
    final api = StudioApiClient(
      httpClient: client,
      cloudflareAuth: _FakeCloudflareAuth()
        ..token = 'cf-token-abc'
        ..mode = 'api_token',
    );
    await api.getCloudflareProjects();
    await api.selectCloudflareProject('demo-site');
    api.setCloudflareBuildFiles({
      '../outside.html': Uint8List.fromList(utf8.encode('bad')),
    });

    await expectLater(
      api.publishCloudflare('preview'),
      throwsA(isA<ArgumentError>()),
    );
    expect(
      client.calls,
      isNot(
        contains(
          'GET $_apiPrefix/accounts/account-1/pages/projects/demo-site/upload-token',
        ),
      ),
    );
  });

  test('connectCloudflareWithToken verifies token via accounts API and sets api_token mode', () async {
    final client = _CloudflareMockClient();
    final auth = _FakeCloudflareAuth();
    final api = StudioApiClient(httpClient: client, cloudflareAuth: auth);

    await api.connectCloudflareWithToken('  cf-token-abc  ');
    final status = await api.getCloudflareStatus();

    expect(status.authenticated, isTrue);
    expect(status.authMode, 'api_token');
    expect(status.accountId, 'account-1');
    expect(await auth.accessToken(), 'cf-token-abc');
    expect(client.calls, contains('GET $_apiPrefix/accounts'));
    expect(client.authorizationHeaders, contains('Bearer cf-token-abc'));
  });

  test('connectCloudflareWithToken rejects empty token without storing credentials', () async {
    final client = _CloudflareMockClient();
    final auth = _FakeCloudflareAuth();
    final api = StudioApiClient(httpClient: client, cloudflareAuth: auth);

    await expectLater(
      api.connectCloudflareWithToken('   '),
      throwsA(isA<ApiException>()),
    );
    expect(await auth.accessToken(), isNull);
    expect(client.calls, isEmpty);
  });

  test('connectCloudflareWithToken verify failure does not store the token', () async {
    final client = _CloudflareMockClient()..failAccounts = true;
    final auth = _FakeCloudflareAuth();
    final api = StudioApiClient(httpClient: client, cloudflareAuth: auth);

    await expectLater(
      api.connectCloudflareWithToken('bad-token'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
    );
    expect(await auth.accessToken(), isNull);
    expect(auth.authMode, isNull);
    expect((await api.getCloudflareStatus()).authenticated, isFalse);
  });

  test('disconnectCloudflare clears the stored token and preferences', () async {
    final client = _CloudflareMockClient();
    final auth = _FakeCloudflareAuth();
    final api = StudioApiClient(httpClient: client, cloudflareAuth: auth);

    await api.connectCloudflareWithToken('cf-token-abc');
    await api.selectCloudflareProject('demo-site');
    expect(await auth.readPreference('account'), isNotNull);
    expect(await auth.readPreference('project'), 'demo-site');

    await api.disconnectCloudflare();

    expect(await auth.accessToken(), isNull);
    expect(auth.authMode, isNull);
    expect(await auth.readPreference('account'), isNull);
    expect(await auth.readPreference('project'), isNull);
    expect((await api.getCloudflareStatus()).authenticated, isFalse);
  });
}
