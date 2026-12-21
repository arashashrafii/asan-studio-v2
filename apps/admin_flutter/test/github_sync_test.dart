import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/main.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/arvan_cloud_publisher.dart';
import 'package:asan_studio/services/ftp_publisher.dart';
import 'package:asan_studio/services/github_oauth_service.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/incremental_publish.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/services/pure_dart_zip.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/state/studio_controller.dart';

class _FakeGitHubOAuthBridge implements GitHubOAuthBridge {
  final HostSecretStore _secrets = _MemorySecretStore();
  final StreamController<String> _incoming =
      StreamController<String>.broadcast();
  Future<String> Function(String authUrl, String expectedState)? onLaunch;
  String? queuedPendingCallback;
  int prepareCount = 0;

  @override
  void prepareAuthorization() {
    prepareCount++;
  }

  @override
  Future<String?> readPending() => _secrets.readSecret('github.oauth.pending');

  @override
  Future<void> writePending(String value) =>
      _secrets.writeSecret('github.oauth.pending', value);

  @override
  Future<void> deletePending() => _secrets.deleteSecret('github.oauth.pending');

  @override
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  }) async {
    if (onLaunch != null) {
      return onLaunch!(authUrl, expectedState);
    }
    return 'asanstudio://github-oauth/callback?sessionCode=sess_test_123&state=$expectedState';
  }

  @override
  Future<String?> takePendingCallback() async {
    final next = queuedPendingCallback;
    queuedPendingCallback = null;
    return next;
  }

  void emitIncoming(String url) => _incoming.add(url);

  @override
  Stream<String> get incomingCallbacks => _incoming.stream;
}

class _MemorySecretStore implements HostSecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> readSecret(String key) async => values[key];

  @override
  Future<void> writeSecret(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    values.remove(key);
  }
}

class _FakeGitHubRepoServer {
  final String owner = 'arash';
  final String repo = 'my-studio';
  final String branch = 'main';
  final Map<String, Uint8List> blobsByPath = {};
  final Map<String, Uint8List> blobsBySha = {};
  bool repoExists = true;
  bool isPrivate = true;
  bool canPush = true;
  bool revokePushOnMutationCheck = false;
  int repoMetadataReads = 0;
  final List<String> mutationRequests = [];
  bool denyNextBlobCreate = false;
  final Map<String, Uint8List> altThemeFiles = {};
  final Map<String, Uint8List> altBlobsBySha = {};

  void seedAltThemeFiles(Map<String, Uint8List> files) {
    altThemeFiles.clear();
    altBlobsBySha.clear();
    files.forEach((path, bytes) {
      final sha = IncrementalPublishHelper.computeGitBlobSha1(bytes);
      altThemeFiles[path] = bytes;
      altBlobsBySha[sha] = bytes;
    });
  }

  String commitSha = 'commit-initial';
  String commitMessage = 'Initial Asan Studio commit';
  String treeSha = 'tree-initial';
  int commitSeq = 1;

  _FakeGitHubRepoServer();

  void seedFiles(Map<String, Uint8List> files) {
    blobsByPath.clear();
    files.forEach((path, bytes) {
      final sha = IncrementalPublishHelper.computeGitBlobSha1(bytes);
      blobsByPath[path] = bytes;
      blobsBySha[sha] = bytes;
    });
  }

  MockClient createClient() {
    return MockClient((req) async {
      final path = req.url.path;
      final method = req.method.toUpperCase();
      if ((method == 'POST' || method == 'PUT' || method == 'PATCH') &&
          (path.startsWith('/repos/') ||
              path == '/user/repos' ||
              path.startsWith('/orgs/'))) {
        mutationRequests.add('$method $path');
      }

      if (path.startsWith('/repos/$owner/other-theme')) {
        if (method == 'GET' && path == '/repos/$owner/other-theme') {
          return http.Response(
            jsonEncode({
              'full_name': '$owner/other-theme',
              'name': 'other-theme',
              'private': true,
              'permissions': {'push': true},
              'default_branch': branch,
              'html_url': 'https://github.com/$owner/other-theme',
              'owner': {'login': owner},
            }),
            200,
          );
        }
        if (method == 'GET' &&
            path.startsWith('/repos/$owner/other-theme/git/trees/')) {
          return http.Response(
            jsonEncode({
              'sha': treeSha,
              'tree': [
                for (final entry in altThemeFiles.entries)
                  {
                    'path': entry.key,
                    'type': 'blob',
                    'size': entry.value.length,
                    'sha': IncrementalPublishHelper.computeGitBlobSha1(
                      entry.value,
                    ),
                  },
              ],
            }),
            200,
          );
        }
        if (method == 'GET' &&
            path.startsWith('/repos/$owner/other-theme/git/blobs/')) {
          final sha = path.split('/').last;
          final bytes = altBlobsBySha[sha];
          if (bytes == null) {
            return http.Response(
              jsonEncode({'message': 'Blob not found'}),
              404,
            );
          }
          return http.Response(
            jsonEncode({
              'sha': sha,
              'encoding': 'base64',
              'content': base64Encode(bytes),
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'message': 'Unhandled: $method $path'}),
          404,
        );
      }

      if (method == 'GET' && path == '/user') {
        return http.Response(jsonEncode({'login': owner}), 200);
      }
      if (method == 'GET' && path == '/user/repos') {
        if (!repoExists) return http.Response('[]', 200);
        return http.Response(
          jsonEncode([
            {
              'full_name': '$owner/$repo',
              'name': repo,
              'private': isPrivate,
              'permissions': {'push': canPush},
              'default_branch': branch,
              'html_url': 'https://github.com/$owner/$repo',
              'owner': {'login': owner},
            },
          ]),
          200,
        );
      }
      if (method == 'GET' && path == '/repos/$owner/$repo') {
        repoMetadataReads++;
        if (!repoExists) {
          return http.Response(jsonEncode({'message': 'Not Found'}), 404);
        }
        return http.Response(
          jsonEncode({
            'full_name': '$owner/$repo',
            'name': repo,
            'private': isPrivate,
            'permissions': {
              'push':
                  canPush &&
                  !(revokePushOnMutationCheck && repoMetadataReads >= 2),
            },
            'default_branch': branch,
            'html_url': 'https://github.com/$owner/$repo',
          }),
          200,
        );
      }
      if (method == 'POST' &&
          (path == '/user/repos' || path == '/orgs/$owner/repos')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        repoExists = true;
        isPrivate = body['private'] == true;
        return http.Response(
          jsonEncode({
            'full_name': '$owner/${body['name']}',
            'name': body['name'],
            'private': isPrivate,
            'permissions': {'push': canPush},
            'default_branch': branch,
            'html_url': 'https://github.com/$owner/${body['name']}',
          }),
          201,
        );
      }
      if (method == 'GET' &&
          path == '/repos/$owner/$repo/git/ref/heads/$branch') {
        if (!repoExists || blobsByPath.isEmpty) {
          return http.Response(jsonEncode({'message': 'Not Found'}), 404);
        }
        return http.Response(
          jsonEncode({
            'ref': 'refs/heads/$branch',
            'object': {'sha': commitSha},
          }),
          200,
        );
      }
      if (method == 'GET' &&
          path.startsWith('/repos/$owner/$repo/git/commits/')) {
        return http.Response(
          jsonEncode({
            'sha': commitSha,
            'message': commitMessage,
            'tree': {'sha': treeSha},
            'committer': {'date': '2026-12-09T04:00:00Z'},
          }),
          200,
        );
      }
      if (method == 'GET' &&
          path.startsWith('/repos/$owner/$repo/git/trees/')) {
        return http.Response(
          jsonEncode({
            'sha': treeSha,
            'tree': [
              for (final entry in blobsByPath.entries)
                {
                  'path': entry.key,
                  'type': 'blob',
                  'size': entry.value.length,
                  'sha': IncrementalPublishHelper.computeGitBlobSha1(
                    entry.value,
                  ),
                },
            ],
          }),
          200,
        );
      }
      if (method == 'GET' &&
          path.startsWith('/repos/$owner/$repo/git/blobs/')) {
        final sha = path.split('/').last;
        final bytes = blobsBySha[sha];
        if (bytes == null) {
          return http.Response(jsonEncode({'message': 'Blob not found'}), 404);
        }
        return http.Response(
          jsonEncode({
            'sha': sha,
            'encoding': 'base64',
            'content': base64Encode(bytes),
          }),
          200,
        );
      }
      if (method == 'PUT' && path.startsWith('/repos/$owner/$repo/contents/')) {
        commitSha = 'commit-init-${commitSeq++}';
        return http.Response(
          jsonEncode({
            'commit': {'sha': commitSha},
          }),
          201,
        );
      }
      if (method == 'POST' && path == '/repos/$owner/$repo/git/blobs') {
        if (denyNextBlobCreate) {
          denyNextBlobCreate = false;
          return http.Response(
            jsonEncode({'message': 'Resource not accessible by integration'}),
            403,
          );
        }
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final bytes = Uint8List.fromList(
          base64Decode(body['content'] as String),
        );
        final sha = IncrementalPublishHelper.computeGitBlobSha1(bytes);
        blobsBySha[sha] = bytes;
        return http.Response(jsonEncode({'sha': sha}), 201);
      }
      if (method == 'POST' && path == '/repos/$owner/$repo/git/trees') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final items = (body['tree'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        blobsByPath.clear();
        for (final item in items) {
          final itemPath = item['path'] as String;
          final itemSha = item['sha'] as String;
          final bytes = blobsBySha[itemSha];
          if (bytes != null) blobsByPath[itemPath] = bytes;
        }
        treeSha = 'tree-${commitSeq++}';
        return http.Response(jsonEncode({'sha': treeSha}), 201);
      }
      if (method == 'POST' && path == '/repos/$owner/$repo/git/commits') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        commitMessage = body['message'] as String? ?? commitMessage;
        commitSha = 'commit-${commitSeq++}';
        return http.Response(jsonEncode({'sha': commitSha}), 201);
      }
      if (method == 'PATCH' &&
          path == '/repos/$owner/$repo/git/refs/heads/$branch') {
        return http.Response(
          jsonEncode({
            'object': {'sha': commitSha},
          }),
          200,
        );
      }
      if (method == 'POST' && path == '/repos/$owner/$repo/git/refs') {
        return http.Response(
          jsonEncode({
            'object': {'sha': commitSha},
          }),
          201,
        );
      }
      if (path == '/api/github-oauth/status') {
        return http.Response(
          jsonEncode({
            'configured': true,
            'callbackUrl': 'https://studio.example/api/github-oauth/callback',
          }),
          200,
        );
      }
      if (method == 'GET' && path == '/api/github-oauth/url') {
        return http.Response(
          jsonEncode({
            'url':
                'https://github.com/login/oauth/authorize?client_id=cid&state=state_xyz',
            'state': 'state_xyz',
            'callbackUrl': 'https://studio.example/api/github-oauth/callback',
            'platform': req.url.queryParameters['platform'] ?? 'web',
          }),
          200,
        );
      }
      if (method == 'POST' && path == '/api/github-oauth/exchange') {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final sessionCode = body['sessionCode'] as String? ?? '';
        if (sessionCode.isEmpty) {
          return http.Response(
            jsonEncode({'error': 'Missing sessionCode'}),
            400,
          );
        }
        return http.Response(
          jsonEncode({'accessToken': 'gho_oauth_token_123', 'username': owner}),
          200,
        );
      }

      return http.Response(
        jsonEncode({'message': 'Unhandled: $method $path'}),
        404,
      );
    });
  }
}

/// Cloudflare gateway stub that records publishes; the real GitHub backup
/// path (fake repository server above) is exercised end to end.
/// Fake Hugo builder seam (no Pure-Dart renderer anymore; the real engine
/// returns null under FLUTTER_TEST).
Future<Map<String, Uint8List>?> _fakeHugoBuilder(
  String contentJson,
  Map<String, Uint8List> media, {
  String themeId = 'asan-starter',
}) async => {'index.html': Uint8List.fromList(utf8.encode(contentJson))};

class _StubCloudflareApi extends StudioApiClient {
  int publishCalls = 0;
  bool throwOnPublish = false;
  String? projectName;

  _StubCloudflareApi({
    required http.Client httpClient,
    required OfflineStore store,
  }) : super(
         httpClient: httpClient,
         store: store,
         hugoBuilder: _fakeHugoBuilder,
       );

  @override
  Future<CloudflareStatus> getCloudflareStatus() async => CloudflareStatus(
    authenticated: true,
    accountId: 'test-account',
    projectName: projectName,
  );

  @override
  Future<List<CloudflareProject>> getCloudflareProjects() async => const [];

  @override
  Future<CloudflareProject?> findCloudflareProject(String name) async =>
      name == projectName
      ? CloudflareProject(name: name, productionBranch: 'main')
      : null;

  @override
  Future<CloudflareProject> createCloudflareProject(String name) async {
    projectName = name;
    return CloudflareProject(name: name, productionBranch: 'main');
  }

  @override
  void setCloudflareBuildFiles(Map<String, Uint8List> files) {}

  @override
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  }) async {
    publishCalls++;
    if (throwOnPublish) {
      throw const ApiException('Cloudflare publish failed');
    }
    return CloudflarePublishResult(
      url: 'https://$projectName.pages.dev',
      verified: true,
      environment: environment,
      projectName: projectName,
      providerId: 'cloudflare-pages',
    );
  }
}

/// Static GitHub Pages publish stub; backup still uses the real publisher
/// code against the fake repository server.
class _StubGitHubPagesPublisher extends GitHubPagesPublisher {
  int publishCalls = 0;
  bool throwOnPublish = false;

  _StubGitHubPagesPublisher({
    required super.httpClient,
    required super.secretStore,
  });

  @override
  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'gh-pages',
    void Function(String message)? onProgress,
  }) async {
    publishCalls++;
    if (throwOnPublish) {
      throw const ApiException('GitHub Pages publish failed');
    }
    return CloudflarePublishResult(
      url: 'https://arash.github.io/my-studio/',
      verified: true,
      providerId: 'github-pages',
      projectName: repoNameOverride ?? 'arash/my-studio',
      totalFiles: rawFiles.length,
      uploadedFiles: rawFiles.length,
    );
  }
}

class _StubArvanPublisher extends ArvanCloudPublisher {
  int publishCalls = 0;
  bool throwOnPublish = false;

  _StubArvanPublisher({required super.httpClient, required super.secretStore});

  @override
  Future<ArvanCloudStatus> loadStatus() async => const ArvanCloudStatus(
    connected: true,
    bucketName: 'my-bucket',
    region: 'ir-thr-at1',
    endpoint: 's3.ir-thr-at1.arvanstorage.ir',
  );

  @override
  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    required String derivedBucketSlug,
    String? bucketNameOverride,
    String? regionOverride,
    String? endpointOverride,
    void Function(String message)? onProgress,
  }) async {
    publishCalls++;
    if (throwOnPublish) {
      throw const ApiException('ArvanCloud publish failed');
    }
    return CloudflarePublishResult(
      url: 'https://my-bucket.s3.ir-thr-at1.arvanstorage.ir/index.html',
      verified: true,
      providerId: 'arvan-cloud',
      projectName: bucketNameOverride ?? 'my-bucket',
      totalFiles: rawFiles.length,
      uploadedFiles: rawFiles.length,
    );
  }
}

class _StubFtpPublisher extends FtpPublisher {
  int publishCalls = 0;
  bool throwOnPublish = false;

  _StubFtpPublisher({required super.secretStore});

  @override
  Future<FtpStatus> loadStatus() async => const FtpStatus(
    configured: true,
    host: 'ftp.example.com',
    port: 21,
    username: 'site-user',
    remotePath: '/public_html',
  );

  @override
  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    FtpCredentials? overrideCredentials,
    void Function(String message)? onProgress,
  }) async {
    publishCalls++;
    if (throwOnPublish) {
      throw const ApiException('FTP publish failed');
    }
    return CloudflarePublishResult(
      url: 'https://ftp.example.com/index.html',
      verified: true,
      providerId: 'ftp',
      projectName: 'ftp.example.com',
      totalFiles: rawFiles.length,
      uploadedFiles: rawFiles.length,
    );
  }
}

typedef _PostPublishFixture = ({
  StudioController ctrl,
  _FakeGitHubRepoServer server,
  _StubCloudflareApi cloudflare,
  _StubGitHubPagesPublisher gitHubPages,
  _StubArvanPublisher arvan,
  _StubFtpPublisher ftp,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('GitHub Sync Status, Push/Update, and Pull', () {
    test(
      'backup denied by GitHub leaves existing tree intact and retry updates snapshot',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        final existingReadme = Uint8List.fromList(
          utf8.encode('Original project notes'),
        );
        final priorBackup = Uint8List.fromList(
          utf8.encode('{"snapshot":"previous"}'),
        );
        server.seedFiles({
          'README.md': existingReadme,
          'backup/studio-content.json': priorBackup,
          'themes/other-project/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"other-project"}'),
          ),
        });
        final originalPaths = server.blobsByPath.keys.toSet();
        final publisher = GitHubPagesPublisher(
          httpClient: server.createClient(),
          secretStore: _MemorySecretStore(),
        );
        await publisher.connect(
          token: 'gho_synthetic_oauth_token',
          repoName: 'arash/my-studio',
        );

        final expectedSnapshot = '{"snapshot":"current"}';
        final files = {
          'themes/current-project/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"current-project"}'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode(expectedSnapshot),
          ),
        };

        server.denyNextBlobCreate = true;
        await expectLater(
          publisher.backupSourceAndData(
            files: files,
            derivedRepoSlug: 'my-studio',
            repoNameOverride: 'arash/my-studio',
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('Grant push access'),
            ),
          ),
        );
        expect(server.blobsByPath.keys.toSet(), originalPaths);
        expect(server.blobsByPath['backup/studio-content.json'], priorBackup);
        expect(server.blobsByPath['README.md'], existingReadme);

        final result = await publisher.backupSourceAndData(
          files: files,
          derivedRepoSlug: 'my-studio',
          repoNameOverride: 'arash/my-studio',
        );
        expect(result.verified, isTrue);
        expect(server.isPrivate, isTrue);
        expect(
          server.blobsByPath.keys,
          containsAll([
            'README.md',
            'themes/other-project/theme.json',
            'themes/current-project/theme.json',
            'backup/studio-content.json',
          ]),
        );
        expect(
          utf8.decode(server.blobsByPath['backup/studio-content.json']!),
          expectedSnapshot,
        );
        expect(server.blobsByPath['README.md'], existingReadme);
      },
    );

    test(
      'inspectRepoSyncStatus detects new repo, exact sync, and local modifications',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer()..repoExists = false;
        final publisher = GitHubPagesPublisher(
          httpClient: server.createClient(),
          secretStore: _MemorySecretStore(),
        );
        await publisher.connect(
          token: 'ghp_test_token',
          repoName: 'arash/my-studio',
        );

        final localFiles = <String, Uint8List>{
          'themes/custom-a/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"custom-a"}'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode('{"version":2}'),
          ),
        };

        final missingStatus = await publisher.inspectRepoSyncStatus(
          derivedRepoSlug: 'my-studio',
          repoNameOverride: 'arash/my-studio',
          branch: 'main',
          localFiles: localFiles,
        );
        expect(missingStatus.repoExists, isFalse);
        expect(missingStatus.localChangedCount, 2);

        await expectLater(
          publisher.backupSourceAndData(
            files: localFiles,
            derivedRepoSlug: 'my-studio',
            repoNameOverride: 'arash/my-studio',
            branch: 'main',
            commitMessage: 'First commit from Asan Studio',
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('not found'),
            ),
          ),
        );
        expect(server.repoExists, isFalse);
        expect(server.mutationRequests, isEmpty);

        server.repoExists = true;
        server.seedFiles(localFiles);
        final syncedStatus = await publisher.inspectRepoSyncStatus(
          derivedRepoSlug: 'my-studio',
          repoNameOverride: 'arash/my-studio',
          branch: 'main',
          localFiles: localFiles,
        );
        expect(syncedStatus.repoExists, isTrue);
        expect(syncedStatus.branchExists, isTrue);
        expect(syncedStatus.localChangedCount, 0);
        expect(syncedStatus.localUnchangedCount, 2);
        expect(syncedStatus.lastCommitMessage, 'Initial Asan Studio commit');

        // Modify 1 local file and add 1 file -> changedCount == 2, unchangedCount == 1
        final updatedLocal = <String, Uint8List>{
          'themes/custom-a/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"custom-a"}'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode('{"version":2,"edited":true}'),
          ),
          'themes/custom-a/layouts/index.html': Uint8List.fromList(
            utf8.encode('<h1>Hi</h1>'),
          ),
        };
        final dirtyStatus = await publisher.inspectRepoSyncStatus(
          derivedRepoSlug: 'my-studio',
          repoNameOverride: 'arash/my-studio',
          branch: 'main',
          localFiles: updatedLocal,
        );
        expect(dirtyStatus.localChangedCount, 2);
        expect(dirtyStatus.localUnchangedCount, 1);
      },
    );

    test(
      'backup fails closed for public, read-only, missing, or newly revoked destinations',
      () async {
        final scenarios =
            <({String name, void Function(_FakeGitHubRepoServer) configure})>[
              (name: 'public', configure: (server) => server.isPrivate = false),
              (
                name: 'read-only',
                configure: (server) => server.canPush = false,
              ),
              (
                name: 'missing',
                configure: (server) => server.repoExists = false,
              ),
              (
                name: 'permission revoked before first mutation',
                configure: (server) => server.revokePushOnMutationCheck = true,
              ),
            ];
        for (final scenario in scenarios) {
          SharedPreferences.setMockInitialValues({});
          final server = _FakeGitHubRepoServer();
          server.seedFiles({
            'README.md': Uint8List.fromList(utf8.encode('existing')),
          });
          scenario.configure(server);
          final publisher = GitHubPagesPublisher(
            httpClient: server.createClient(),
            secretStore: _MemorySecretStore(),
          );
          await publisher.connect(
            token: 'gho_synthetic_oauth_token',
            repoName: 'arash/my-studio',
          );

          await expectLater(
            publisher.backupSourceAndData(
              files: {
                'themes/current/theme.json': Uint8List.fromList(
                  utf8.encode('{"id":"current"}'),
                ),
                'backup/studio-content.json': Uint8List.fromList(
                  utf8.encode('{"snapshot":"new"}'),
                ),
              },
              derivedRepoSlug: 'my-studio',
              repoNameOverride: 'arash/my-studio',
            ),
            throwsA(isA<ApiException>()),
            reason: scenario.name,
          );
          expect(server.mutationRequests, isEmpty, reason: scenario.name);
        }
      },
    );

    test(
      'publishing selection alone does not set backup destination',
      () async {
        SharedPreferences.setMockInitialValues({
          'studio-github-repo-v1': 'arash/publishing-site',
        });
        final server = _FakeGitHubRepoServer();
        final publisher = GitHubPagesPublisher(
          httpClient: server.createClient(),
          secretStore: _MemorySecretStore(),
        );
        await publisher.connect(token: 'gho_synthetic_oauth_token');
        await publisher.loadStatus();
        expect(publisher.backupRepositoryName, isNull);
        await expectLater(
          publisher.backupSourceAndData(
            files: {
              'backup/studio-content.json': Uint8List.fromList(
                utf8.encode('{"snapshot":"new"}'),
              ),
            },
            derivedRepoSlug: 'publishing-site',
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('Choose a private GitHub backup repository'),
            ),
          ),
        );
        expect(server.mutationRequests, isEmpty);

        await publisher.selectBackupRepository('arash/my-studio');
        await publisher.selectRepository('arash/publishing-site');
        expect(publisher.backupRepositoryName, 'arash/my-studio');
        expect(
          (await publisher.loadStatus()).repoName,
          'arash/publishing-site',
        );
        expect(publisher.backupRepositoryName, 'arash/my-studio');

        server.isPrivate = false;
        await expectLater(
          publisher.selectBackupRepository('arash/my-studio'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('public'),
            ),
          ),
        );
        server.isPrivate = true;
        server.canPush = false;
        await expectLater(
          publisher.selectBackupRepository('arash/my-studio'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              contains('write access'),
            ),
          ),
        );
      },
    );

    test(
      'public theme source does not bind backup; private source binds once and a later import from another repo does not redirect it',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        Map<String, Uint8List> themeFiles(String id, String name) => {
          'theme.json': Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'id': id,
                'name': name,
                'version': '1.0.0',
                'studioContractVersion': '1',
              }),
            ),
          ),
          'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'layouts/index.html': Uint8List.fromList(
            utf8.encode('<html>$name</html>'),
          ),
        };
        server.isPrivate = false;
        server.seedFiles(themeFiles('pub-theme', 'Pub Theme'));
        server.seedAltThemeFiles(themeFiles('alt-theme', 'Alt Theme'));

        final httpClient = server.createClient();
        final store = OfflineStore();
        final pub = GitHubPagesPublisher(
          httpClient: httpClient,
          secretStore: _MemorySecretStore(),
        );
        final ctrl = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: StudioApiClient(httpClient: httpClient, store: store),
          publishing: PublishingController(
            api: StudioApiClient(httpClient: httpClient, store: store),
            gitHub: pub,
          ),
        );
        await ctrl.init();
        await ctrl.initializeSite('new-site', siteName: 'Bind Studio');
        await ctrl.connectGitHub(
          token: 'gho_synthetic_oauth_token',
          repoName: 'arash/my-studio',
        );
        expect(ctrl.gitHubBackupRepositoryName, isNull);

        // Public source: import succeeds but never becomes the backup destination.
        final pubImported = await ctrl.importThemeFromGitHub(
          repoFullName: 'arash/my-studio',
        );
        expect(pubImported.id, 'pub-theme');
        expect(ctrl.gitHubBackupRepositoryName, isNull);

        // Same source now private+writable: successful import binds it.
        server.isPrivate = true;
        await ctrl.importThemeFromGitHub(repoFullName: 'arash/my-studio');
        expect(ctrl.gitHubBackupRepositoryName, 'arash/my-studio');

        // A later import from a different private writable repo must not
        // silently redirect the already selected backup destination.
        final altImported = await ctrl.importThemeFromGitHub(
          repoFullName: 'arash/other-theme',
        );
        expect(altImported.id, 'alt-theme');
        expect(ctrl.gitHubBackupRepositoryName, 'arash/my-studio');
      },
    );

    test(
      'backup refuses to overwrite or prune protected theme source files, but allows identical overlap',
      () async {
        Uint8List bytes(String value) => Uint8List.fromList(utf8.encode(value));

        Future<GitHubPagesPublisher> connectedPublisher(
          _FakeGitHubRepoServer server,
        ) async {
          final publisher = GitHubPagesPublisher(
            httpClient: server.createClient(),
            secretStore: _MemorySecretStore(),
          );
          await publisher.connect(
            token: 'gho_synthetic_oauth_token',
            repoName: 'arash/my-studio',
          );
          return publisher;
        }

        // 1) Diverged overlap (subdir import layout themes/<id>/): the backup
        // would overwrite a protected source file -> fail closed, no writes.
        {
          SharedPreferences.setMockInitialValues({});
          final server = _FakeGitHubRepoServer();
          server.seedFiles({
            'themes/mytheme/theme.json': bytes('{"id":"mytheme","v":1}'),
            'themes/mytheme/layouts/index.html': bytes('<html>source</html>'),
          });
          final publisher = await connectedPublisher(server);
          await expectLater(
            publisher.backupSourceAndData(
              files: {
                'themes/mytheme/theme.json': bytes('{"id":"mytheme","v":2}'),
                'backup/studio-content.json': bytes('{"snapshot":1}'),
              },
              derivedRepoSlug: 'my-studio',
              repoNameOverride: 'arash/my-studio',
              pruneThemePrefix: 'themes/mytheme',
              protectedRepoPaths: {
                'themes/mytheme/theme.json',
                'themes/mytheme/layouts/index.html',
              },
            ),
            throwsA(
              isA<ApiException>().having(
                (error) => error.message,
                'message',
                contains('theme source'),
              ),
            ),
          );
          expect(server.mutationRequests, isEmpty);
          expect(
            utf8.decode(server.blobsByPath['themes/mytheme/theme.json']!),
            '{"id":"mytheme","v":1}',
          );
        }

        // 2) Prune overlap: a protected source file under the prune prefix
        // that is absent from the backup payload must not be deleted.
        {
          SharedPreferences.setMockInitialValues({});
          final server = _FakeGitHubRepoServer();
          server.seedFiles({
            'themes/mytheme/theme.json': bytes('{"id":"mytheme"}'),
            'themes/mytheme/stale-source.txt': bytes('keep me'),
          });
          final publisher = await connectedPublisher(server);
          await expectLater(
            publisher.backupSourceAndData(
              files: {
                'themes/mytheme/theme.json': bytes('{"id":"mytheme"}'),
                'backup/studio-content.json': bytes('{"snapshot":1}'),
              },
              derivedRepoSlug: 'my-studio',
              repoNameOverride: 'arash/my-studio',
              pruneThemePrefix: 'themes/mytheme',
              protectedRepoPaths: {
                'themes/mytheme/theme.json',
                'themes/mytheme/stale-source.txt',
              },
            ),
            throwsA(
              isA<ApiException>().having(
                (error) => error.message,
                'message',
                contains('theme source'),
              ),
            ),
          );
          expect(server.mutationRequests, isEmpty);
          expect(
            utf8.decode(server.blobsByPath['themes/mytheme/stale-source.txt']!),
            'keep me',
          );
        }

        // 3) Identical overlap: source files already match the backup payload,
        // so the push proceeds and leaves them byte-identical while writing
        // the backup-only paths.
        {
          SharedPreferences.setMockInitialValues({});
          final server = _FakeGitHubRepoServer();
          server.seedFiles({
            'themes/mytheme/theme.json': bytes('{"id":"mytheme"}'),
            'themes/mytheme/layouts/index.html': bytes('<html>source</html>'),
          });
          final publisher = await connectedPublisher(server);
          final result = await publisher.backupSourceAndData(
            files: {
              'themes/mytheme/theme.json': bytes('{"id":"mytheme"}'),
              'themes/mytheme/layouts/index.html': bytes('<html>source</html>'),
              'backup/studio-content.json': bytes('{"snapshot":1}'),
              'asan-studio-backup.json': bytes('{"manifest":1}'),
            },
            derivedRepoSlug: 'my-studio',
            repoNameOverride: 'arash/my-studio',
            pruneThemePrefix: 'themes/mytheme',
            protectedRepoPaths: {
              'themes/mytheme/theme.json',
              'themes/mytheme/layouts/index.html',
            },
          );
          expect(result.verified, isTrue);
          expect(
            utf8.decode(server.blobsByPath['themes/mytheme/theme.json']!),
            '{"id":"mytheme"}',
          );
          expect(
            utf8.decode(
              server.blobsByPath['themes/mytheme/layouts/index.html']!,
            ),
            '<html>source</html>',
          );
          expect(
            utf8.decode(server.blobsByPath['backup/studio-content.json']!),
            '{"snapshot":1}',
          );
          expect(
            utf8.decode(server.blobsByPath['asan-studio-backup.json']!),
            '{"manifest":1}',
          );
        }
      },
    );

    test(
      'same-repo backup fails closed on root backup-path collision and backs up beside a clean root import',
      () async {
        Map<String, Uint8List> rootThemeFiles(String id, String name) => {
          'theme.json': Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'id': id,
                'name': name,
                'version': '1.0.0',
                'studioContractVersion': '1',
              }),
            ),
          ),
          'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'layouts/index.html': Uint8List.fromList(
            utf8.encode('<html>$name</html>'),
          ),
        };

        Future<({StudioController ctrl, _FakeGitHubRepoServer server})>
        controllerFor(Map<String, Uint8List> seed) async {
          SharedPreferences.setMockInitialValues({});
          final server = _FakeGitHubRepoServer()..seedFiles(seed);
          final httpClient = server.createClient();
          final store = OfflineStore();
          final pub = GitHubPagesPublisher(
            httpClient: httpClient,
            secretStore: _MemorySecretStore(),
          );
          final ctrl = StudioController(
            store: store,
            mediaService: OfflineMediaService(store),
            api: StudioApiClient(httpClient: httpClient, store: store),
            publishing: PublishingController(
              api: StudioApiClient(httpClient: httpClient, store: store),
              gitHub: pub,
            ),
          );
          await ctrl.init();
          await ctrl.initializeSite('new-site', siteName: 'Overlap Studio');
          await ctrl.connectGitHub(
            token: 'gho_synthetic_oauth_token',
            repoName: 'arash/my-studio',
          );
          return (ctrl: ctrl, server: server);
        }

        // A root source file literally at backup/studio-content.json overlaps
        // the backup output path when the same repo is the destination.
        {
          final marker = Uint8List.fromList(
            utf8.encode('{"sourceMarker":true}'),
          );
          final seeded = rootThemeFiles('collide-theme', 'Collide Theme');
          seeded['backup/studio-content.json'] = marker;
          final fixture = await controllerFor(seeded);
          await fixture.ctrl.importThemeFromGitHub(
            repoFullName: 'arash/my-studio',
          );
          expect(fixture.ctrl.gitHubBackupRepositoryName, 'arash/my-studio');

          await expectLater(
            fixture.ctrl.backupThemeAndDataToGitHub(),
            throwsA(
              isA<ApiException>().having(
                (error) => error.message,
                'message',
                contains('theme source'),
              ),
            ),
          );
          expect(fixture.server.mutationRequests, isEmpty);
          expect(
            fixture.server.blobsByPath['backup/studio-content.json'],
            marker,
          );
        }

        // A clean root import backs up beside its source files without
        // touching them.
        {
          final seeded = rootThemeFiles('clean-theme', 'Clean Theme');
          final fixture = await controllerFor(seeded);
          await fixture.ctrl.importThemeFromGitHub(
            repoFullName: 'arash/my-studio',
          );
          expect(fixture.ctrl.gitHubBackupRepositoryName, 'arash/my-studio');

          final result = await fixture.ctrl.backupThemeAndDataToGitHub();
          expect(result.verified, isTrue);
          for (final entry in seeded.entries) {
            expect(
              fixture.server.blobsByPath[entry.key],
              entry.value,
              reason: 'source file ${entry.key} must stay untouched',
            );
          }
          expect(
            fixture.server.blobsByPath.keys,
            containsAll([
              'themes/clean-theme/theme.json',
              'themes/clean-theme/layouts/index.html',
              'backup/studio-content.json',
              'asan-studio-backup.json',
            ]),
          );
        }
      },
    );

    test(
      'pullSourceAndData restores content + theme bundles and skips unsafe traversal paths',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        server.seedFiles({
          'themes/editorial/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"editorial","name":"Editorial"}'),
          ),
          'themes/editorial/layouts/index.html': Uint8List.fromList(
            utf8.encode('<html>Home</html>'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode(
              '{"version":2,"content":{"schemaVersion":2,"site":{"name":"Remote Site"},"pages":[],"collections":[],"items":[]}}',
            ),
          ),
          '../evil.txt': Uint8List.fromList(utf8.encode('nope')),
          '.git/HEAD': Uint8List.fromList(utf8.encode('ref: refs/heads/main')),
        });

        final publisher = GitHubPagesPublisher(
          httpClient: server.createClient(),
          secretStore: _MemorySecretStore(),
        );
        await publisher.connect(
          token: 'ghp_test_token',
          repoName: 'arash/my-studio',
        );

        final pulled = await publisher.pullSourceAndData(
          repoFullName: 'arash/my-studio',
          branch: 'main',
        );
        expect(
          pulled.contentBundle?['content']?['site']?['name'],
          'Remote Site',
        );
        expect(pulled.themeBundles.containsKey('editorial'), isTrue);
        expect(
          utf8.decode(pulled.themeBundles['editorial']!['layouts/index.html']!),
          '<html>Home</html>',
        );
        expect(pulled.pulledFileCount, 3);
      },
    );

    test(
      'StudioController push and pull round-trips custom theme and edited content',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        final httpClient = server.createClient();
        final secrets = _MemorySecretStore();
        final store1 = OfflineStore();
        final pub1 = GitHubPagesPublisher(
          httpClient: httpClient,
          secretStore: secrets,
        );
        final ctrl1 = StudioController(
          store: store1,
          mediaService: OfflineMediaService(store1),
          api: StudioApiClient(httpClient: httpClient, store: store1),
          publishing: PublishingController(
            api: StudioApiClient(httpClient: httpClient, store: store1),
            gitHub: pub1,
          ),
        );
        await ctrl1.init();
        await ctrl1.initializeSite('new-site', siteName: 'GitHub Sync Studio');
        ctrl1.createPage(title: 'Synced Page', slug: 'synced-page');
        await ctrl1.saveContent();

        final themeZip = PureDartZip.encode({
          'theme.json': Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'id': 'remote-minimal',
                'name': 'Remote Minimal',
                'version': '1.2.0',
                'studioContractVersion': '1',
              }),
            ),
          ),
          'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'layouts/index.html': Uint8List.fromList(
            utf8.encode('<html>Remote Minimal</html>'),
          ),
        });
        await ctrl1.importThemeFromZipBytes(themeZip);
        await ctrl1.connectGitHub(
          token: 'ghp_test_token',
          repoName: 'arash/my-studio',
        );
        final pushRes = await ctrl1.backupThemeAndDataToGitHub(
          repoName: 'arash/my-studio',
          branch: 'main',
          commitMessage: 'Push custom theme & pages',
        );
        expect(pushRes.verified, isTrue);
        expect(ctrl1.gitHubSyncStatus?.localChangedCount, 0);

        // Fresh second instance pulls cleanly from GitHub.
        SharedPreferences.setMockInitialValues({});
        final store2 = OfflineStore();
        final pub2 = GitHubPagesPublisher(
          httpClient: httpClient,
          secretStore: _MemorySecretStore(),
        );
        final ctrl2 = StudioController(
          store: store2,
          mediaService: OfflineMediaService(store2),
          api: StudioApiClient(httpClient: httpClient, store: store2),
          publishing: PublishingController(
            api: StudioApiClient(httpClient: httpClient, store: store2),
            gitHub: pub2,
          ),
        );
        await ctrl2.init();
        await ctrl2.connectGitHub(
          token: 'ghp_test_token',
          repoName: 'arash/my-studio',
        );
        await ctrl2.pullThemeAndDataFromGitHub(
          repoFullName: 'arash/my-studio',
          branch: 'main',
        );

        expect(ctrl2.content?.site.name, 'GitHub Sync Studio');
        expect(
          ctrl2.content?.pages.any((p) => p.slug == 'synced-page'),
          isTrue,
        );
        expect(ctrl2.selectedTheme.id, 'remote-minimal');
        final restoredThemeFiles = await ctrl2.readInstalledThemeFiles(
          'remote-minimal',
        );
        expect(
          utf8.decode(restoredThemeFiles['layouts/index.html']!),
          '<html>Remote Minimal</html>',
        );
      },
    );

    test(
      'GitHubOAuthService handles mobile deep-link callback, pending state, and rejects state mismatch',
      () async {
        final server = _FakeGitHubRepoServer();
        final bridge = _FakeGitHubOAuthBridge();
        final oauth = GitHubOAuthService(
          httpClient: server.createClient(),
          baseUri: Uri.parse('https://studio.example/'),
          bridge: bridge,
        );

        // 1. State mismatch is rejected cleanly and clears pending state.
        bridge.onLaunch = (authUrl, expectedState) async =>
            'asanstudio://github-oauth/callback?sessionCode=sess_bad&state=wrong_state';
        await expectLater(oauth.connect(), throwsA(isA<ApiException>()));
        expect(await oauth.hasPendingAuthorization(), isFalse);

        // 2. If native launch returns without immediate callback, pending state persists
        //    and completes when user returns or pastes asanstudio:// callback URL.
        bridge.onLaunch = (authUrl, expectedState) async =>
            throw const ApiException('Waiting for browser return');
        await expectLater(oauth.connect(), throwsA(isA<ApiException>()));
        expect(await oauth.hasPendingAuthorization(), isTrue);

        final result = await oauth.completeAuthorizationWithCallback(
          'asanstudio://github-oauth/callback?sessionCode=sess_mobile_ok&state=state_xyz',
        );
        expect(result.username, 'arash');
        expect(result.accessToken, 'gho_oauth_token_123');
        expect(await oauth.hasPendingAuthorization(), isFalse);
      },
    );

    test(
      'GitHubOAuthService skips opening popup when status reports OAuth unconfigured',
      () async {
        final unconfiguredClient = MockClient((req) async {
          if (req.url.path == '/api/github-oauth/status') {
            return http.Response(
              jsonEncode({
                'configured': false,
                'callbackUrl':
                    'https://studio.example/api/github-oauth/callback',
              }),
              200,
            );
          }
          return http.Response(jsonEncode({'error': 'not configured'}), 501);
        });
        final bridge = _FakeGitHubOAuthBridge();
        final oauth = GitHubOAuthService(
          httpClient: unconfiguredClient,
          baseUri: Uri.parse('https://studio.example/'),
          bridge: bridge,
        );

        final status = await oauth.getStatus();
        expect(status.configured, isFalse);
        await expectLater(oauth.connect(), throwsA(isA<ApiException>()));
        expect(bridge.prepareCount, 0);
      },
    );

    testWidgets(
      'PublishScreen keeps public Pages target separate from private backup settings',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        server.isPrivate = false;
        server.seedFiles({
          'themes/asan-starter/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"asan-starter","name":"AsanStarter"}'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode(
              '{"version":2,"content":{"schemaVersion":2,"site":{"name":"Pulled Site Name"},"pages":[],"collections":[],"items":[]}}',
            ),
          ),
        });

        final httpClient = server.createClient();
        final store = OfflineStore();
        final api = StudioApiClient(httpClient: httpClient, store: store);
        final oauthBridge = _FakeGitHubOAuthBridge();
        final oauth = GitHubOAuthService(
          httpClient: httpClient,
          baseUri: Uri.parse('https://studio.example/'),
          bridge: oauthBridge,
        );
        final pub = GitHubPagesPublisher(
          httpClient: httpClient,
          secretStore: _MemorySecretStore(),
        );
        final controller = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: api,
          publishing: PublishingController(
            api: api,
            gitHub: pub,
            gitHubOAuth: oauth,
          ),
        );
        await controller.init();
        await controller.initializeSite(
          'new-site',
          siteName: 'Local Site Name',
        );

        await tester.pumpWidget(StudioAdminApp(controller: controller));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Publish').first);
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(ChoiceChip, 'GitHub Pages'));
        await tester.pumpAndSettle();

        // Disconnected UI matches minimal 1-click AI Studio layout (no PAT/username chips).
        expect(
          find.byKey(const ValueKey('gh_oauth_signin_btn')),
          findsOneWidget,
        );
        expect(find.widgetWithText(ChoiceChip, 'Access Token'), findsNothing);
        expect(
          find.widgetWithText(ChoiceChip, 'Public Username'),
          findsNothing,
        );

        // 1-click OAuth sign-in.
        await tester.tap(find.byKey(const ValueKey('gh_oauth_signin_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('gh_account_pill')), findsOneWidget);
        expect(find.text('arash'), findsWidgets);
        expect(find.byKey(const ValueKey('gh_repo_dropdown')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('gh_source_sync_box')),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('gh_repo_selector')), findsOneWidget);
        // GitHub Pages requirements guidance is shown before publishing.
        expect(
          find.byKey(const ValueKey('gh_pages_requirements_box')),
          findsOneWidget,
        );
        expect(find.text('GitHub Pages requirements'), findsOneWidget);
        expect(
          find.textContaining('gh-pages'),
          findsWidgets,
          reason: 'project repositories publish from the gh-pages branch',
        );
        expect(
          tester.widget<SelectableText>(
            find.byKey(const ValueKey('gh_pages_url_preview')),
          ),
          isNotNull,
        );

        // New repository field is pre-filled with the derived site slug.
        final newRepoField = tester.widget<TextField>(
          find.byKey(const ValueKey('gh_new_repo_name_input')),
        );
        expect(newRepoField.controller?.text, 'local-site-name');

        // Public repositories remain valid GitHub Pages publishing targets.
        await tester.ensureVisible(
          find.byKey(const ValueKey('gh_repo_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('gh_repo_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('arash/my-studio').last);
        await tester.pumpAndSettle();

        expect(controller.gitHubStatus?.repoName, 'arash/my-studio');
        expect(controller.gitHubBackupRepositoryName, isNull);
        expect(find.byKey(const ValueKey('gh_push_sync_btn')), findsNothing);
        expect(
          find.byKey(const ValueKey('gh_pages_publish_btn')),
          findsOneWidget,
        );
        expect(server.mutationRequests, isEmpty);

        final settingsBackupBtn = find.byKey(
          const ValueKey('gh_backup_settings_btn'),
        );
        await tester.ensureVisible(settingsBackupBtn);
        await tester.pumpAndSettle();
        await tester.tap(settingsBackupBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('settings_github_backup_btn')),
          findsOneWidget,
        );
        final settingsBackupEntry = find.byKey(
          const ValueKey('settings_github_backup_btn'),
        );
        await tester.ensureVisible(settingsBackupEntry);
        await tester.pumpAndSettle();
        await tester.tap(settingsBackupEntry);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('github_backup_dialog')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('gh_backup_source_selector')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('gh_backup_repo_dropdown')),
          findsOneWidget,
        );
        // Backup shows only private, writable destinations. This account has
        // only a public repository so far, and the create form is collapsed.
        expect(controller.gitHubBackupRepositoryName, isNull);
        await tester.tap(find.byKey(const ValueKey('gh_backup_repo_dropdown')));
        await tester.pumpAndSettle();
        expect(find.text('arash/my-studio'), findsNothing);
        expect(
          find.byKey(const ValueKey('gh_backup_create_repo_btn')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('github_source_show_create_form_btn')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('gh_backup_repo_dropdown')));
        await tester.pumpAndSettle();

        server.isPrivate = true;
        await tester.tap(find.byKey(const ValueKey('gh_refresh_repos_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('gh_backup_repo_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('arash/my-studio').last);
        await tester.pumpAndSettle();
        expect(controller.gitHubBackupRepositoryName, 'arash/my-studio');
        expect(server.mutationRequests, isEmpty);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
        controller.goTo('publish');
        await tester.pumpAndSettle();

        // Create a new repo from the pre-filled website name button.
        final createRepoBtn = find.byKey(const ValueKey('gh_create_repo_btn'));
        await tester.ensureVisible(createRepoBtn);
        await tester.pumpAndSettle();
        await tester.tap(createRepoBtn);
        await tester.pumpAndSettle();
        expect(find.text('arash/local-site-name'), findsWidgets);

        // Re-select arash/my-studio with seeded remote update and test Pull confirmation dialog.
        await tester.ensureVisible(
          find.byKey(const ValueKey('gh_repo_dropdown')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('gh_repo_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('arash/my-studio').last);
        await tester.pumpAndSettle();

        server.seedFiles({
          'themes/asan-starter/theme.json': Uint8List.fromList(
            utf8.encode('{"id":"asan-starter","name":"AsanStarter"}'),
          ),
          'backup/studio-content.json': Uint8List.fromList(
            utf8.encode(
              '{"version":2,"content":{"schemaVersion":2,"site":{"name":"Updated From GitHub"},"pages":[],"collections":[],"items":[]}}',
            ),
          ),
        });
        final pullBtn = find.byKey(const ValueKey('gh_pull_sync_btn'));
        await tester.ensureVisible(pullBtn);
        await tester.pumpAndSettle();
        await tester.tap(pullBtn);
        await tester.pumpAndSettle();

        expect(find.text('Pull Changes from GitHub?'), findsOneWidget);
        await tester.tap(find.text('Pull & Apply'));
        await tester.pumpAndSettle();

        expect(controller.content?.site.name, 'Updated From GitHub');
      },
    );

    testWidgets(
      'PublishScreen displays mobile manual callback fallback when GitHub OAuth is pending and completes sign-in',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        final httpClient = server.createClient();
        final store = OfflineStore();
        final api = StudioApiClient(httpClient: httpClient, store: store);
        final oauthBridge = _FakeGitHubOAuthBridge()
          ..onLaunch = (authUrl, expectedState) async =>
              throw const ApiException(
                'Returned from browser without deep link',
              );
        final oauth = GitHubOAuthService(
          httpClient: httpClient,
          baseUri: Uri.parse('https://studio.example/'),
          bridge: oauthBridge,
        );
        final pub = GitHubPagesPublisher(
          httpClient: httpClient,
          secretStore: _MemorySecretStore(),
        );
        final controller = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: api,
          publishing: PublishingController(
            api: api,
            gitHub: pub,
            gitHubOAuth: oauth,
          ),
        );
        await controller.init();
        await controller.initializeSite('new-site', siteName: 'Mobile Sync');

        await tester.pumpWidget(StudioAdminApp(controller: controller));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Publish').first);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ChoiceChip, 'GitHub Pages'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const ValueKey('gh_oauth_signin_btn')));
        await tester.pumpAndSettle();

        expect(controller.hasPendingGitHubAuth, isTrue);
        expect(
          find.byKey(const ValueKey('gh_manual_callback_box')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const ValueKey('gh_manual_callback_input')),
          'asanstudio://github-oauth/callback?sessionCode=sess_paste_ok&state=state_xyz',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey('gh_manual_callback_submit_btn')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('gh_manual_callback_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(controller.isGitHubConnected, isTrue);
        expect(controller.hasPendingGitHubAuth, isFalse);
        expect(find.byKey(const ValueKey('gh_account_pill')), findsOneWidget);
      },
    );
  });

  group('Post-publish private GitHub backup (#13)', () {
    Future<_PostPublishFixture> fixture({
      bool configureBackupDestination = true,
      String siteName = 'Backup Studio',
    }) async {
      SharedPreferences.setMockInitialValues({});
      final server = _FakeGitHubRepoServer();
      final httpClient = server.createClient();
      final store = OfflineStore();
      final secrets = _MemorySecretStore();
      final cloudflare = _StubCloudflareApi(
        httpClient: httpClient,
        store: store,
      );
      final gitHubPages = _StubGitHubPagesPublisher(
        httpClient: httpClient,
        secretStore: secrets,
      );
      final arvan = _StubArvanPublisher(
        httpClient: httpClient,
        secretStore: _MemorySecretStore(),
      );
      final ftp = _StubFtpPublisher(secretStore: _MemorySecretStore());
      final ctrl = StudioController(
        store: store,
        mediaService: OfflineMediaService(store),
        api: cloudflare,
        publishing: PublishingController(
          api: cloudflare,
          gitHub: gitHubPages,
          arvan: arvan,
          ftp: ftp,
        ),
      );
      await ctrl.init();
      await ctrl.initializeSite('new-site', siteName: siteName);
      await ctrl.connectGitHub(
        token: 'gho_synthetic_oauth_token',
        repoName: 'arash/my-studio',
      );
      if (configureBackupDestination) {
        await ctrl.selectGitHubBackupRepository('arash/my-studio');
      }
      server.mutationRequests.clear();
      return (
        ctrl: ctrl,
        server: server,
        cloudflare: cloudflare,
        gitHubPages: gitHubPages,
        arvan: arvan,
        ftp: ftp,
      );
    }

    String backedUpContent(_PostPublishFixture f) =>
        utf8.decode(f.server.blobsByPath['backup/studio-content.json']!);

    test(
      'successful publish backs up the published snapshot to the private destination',
      () async {
        final f = await fixture();
        addTearDown(f.ctrl.dispose);
        f.ctrl.createPage(title: 'Published Page', slug: 'published-page');

        await f.ctrl.publishCloudflare('production');

        expect(f.cloudflare.publishCalls, 1);
        expect(f.ctrl.lastPublishResult?.providerId, 'cloudflare-pages');
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.succeeded,
        );
        expect(f.ctrl.postPublishBackupError, isNull);
        expect(f.ctrl.publishError, isNull);
        expect(f.ctrl.postPublishBackupResult?.projectName, 'arash/my-studio');
        expect(f.server.mutationRequests, isNotEmpty);
        expect(backedUpContent(f), contains('Published Page'));
        expect(f.server.blobsByPath.keys, contains('asan-studio-backup.json'));
        expect(f.ctrl.lastSuccessfulBackupDestination, 'arash/my-studio');
      },
    );

    test('failed publish never starts a backup', () async {
      final f = await fixture();
      addTearDown(f.ctrl.dispose);
      f.cloudflare.throwOnPublish = true;
      f.ctrl.createPage(title: 'Published Page', slug: 'published-page');

      await f.ctrl.publishCloudflare('production');

      expect(f.cloudflare.publishCalls, 1);
      expect(f.ctrl.lastPublishResult, isNull);
      expect(f.ctrl.postPublishBackupStatus, PostPublishBackupStatus.idle);
      expect(f.ctrl.postPublishBackupResult, isNull);
      expect(f.ctrl.postPublishBackupError, isNull);
      expect(f.ctrl.canRetryPostPublishBackup, isFalse);
      expect(f.server.mutationRequests, isEmpty);
      expect(
        f.server.blobsByPath,
        isNot(contains('backup/studio-content.json')),
      );
    });

    test(
      'missing destination sends nothing, shows the next step, and retry after choosing it does not republish',
      () async {
        final f = await fixture(configureBackupDestination: false);
        addTearDown(f.ctrl.dispose);
        f.ctrl.createPage(title: 'Published Page', slug: 'published-page');

        await f.ctrl.publishCloudflare('production');

        expect(f.cloudflare.publishCalls, 1);
        expect(f.ctrl.lastPublishResult?.providerId, 'cloudflare-pages');
        expect(f.ctrl.publishError, isNull);
        expect(f.ctrl.postPublishBackupStatus, PostPublishBackupStatus.failed);
        expect(
          f.ctrl.postPublishBackupError,
          contains('Choose a private GitHub backup repository'),
        );
        expect(f.ctrl.canRetryPostPublishBackup, isTrue);
        expect(f.server.mutationRequests, isEmpty);
        expect(
          f.server.blobsByPath,
          isNot(contains('backup/studio-content.json')),
        );

        await f.ctrl.selectGitHubBackupRepository('arash/my-studio');
        f.server.mutationRequests.clear();
        await f.ctrl.retryPostPublishBackup();

        expect(
          f.cloudflare.publishCalls,
          1,
          reason: 'retry must not republish',
        );
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.succeeded,
        );
        expect(backedUpContent(f), contains('Published Page'));
      },
    );

    test(
      'destination that turned public or read-only receives no backup data',
      () async {
        for (final scenario in [
          (
            name: 'public',
            breakAccess: (s) => s.isPrivate = false,
            fixAccess: (s) => s.isPrivate = true,
            message: 'public',
          ),
          (
            name: 'read-only',
            breakAccess: (s) => s.canPush = false,
            fixAccess: (s) => s.canPush = true,
            message: 'write access',
          ),
        ]) {
          final f = await fixture();
          addTearDown(f.ctrl.dispose);
          f.ctrl.createPage(title: 'Published Page', slug: 'published-page');
          scenario.breakAccess(f.server);
          f.server.mutationRequests.clear();

          await f.ctrl.publishCloudflare('production');

          expect(f.cloudflare.publishCalls, 1, reason: scenario.name);
          expect(
            f.ctrl.lastPublishResult?.providerId,
            'cloudflare-pages',
            reason: scenario.name,
          );
          expect(
            f.ctrl.postPublishBackupStatus,
            PostPublishBackupStatus.failed,
            reason: scenario.name,
          );
          expect(
            f.ctrl.postPublishBackupError,
            contains(scenario.message),
            reason: scenario.name,
          );
          expect(f.server.mutationRequests, isEmpty, reason: scenario.name);
          expect(
            f.server.blobsByPath,
            isNot(contains('backup/studio-content.json')),
            reason: scenario.name,
          );

          scenario.fixAccess(f.server);
          await f.ctrl.retryPostPublishBackup();
          expect(f.cloudflare.publishCalls, 1, reason: scenario.name);
          expect(
            f.ctrl.postPublishBackupStatus,
            PostPublishBackupStatus.succeeded,
            reason: scenario.name,
          );
        }
      },
    );

    test(
      'backup failure after publish retries only the same published snapshot',
      () async {
        final f = await fixture();
        addTearDown(f.ctrl.dispose);
        f.ctrl.createPage(title: 'Published Page', slug: 'published-page');
        f.server.denyNextBlobCreate = true;

        await f.ctrl.publishCloudflare('production');

        expect(f.cloudflare.publishCalls, 1);
        expect(f.ctrl.postPublishBackupStatus, PostPublishBackupStatus.failed);
        expect(f.ctrl.postPublishBackupError, contains('Grant push access'));
        expect(
          f.server.blobsByPath,
          isNot(contains('backup/studio-content.json')),
        );

        // Editing afterwards must not change what the retry sends.
        f.ctrl.createPage(title: 'Later Edit', slug: 'later-edit');
        await f.ctrl.retryPostPublishBackup();

        expect(
          f.cloudflare.publishCalls,
          1,
          reason: 'retry must not republish',
        );
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.succeeded,
        );
        final snapshot = backedUpContent(f);
        expect(snapshot, contains('Published Page'));
        expect(snapshot, isNot(contains('Later Edit')));
      },
    );

    test(
      'unchanged snapshot after a successful backup writes nothing on the next publish',
      () async {
        final f = await fixture();
        addTearDown(f.ctrl.dispose);
        f.ctrl.createPage(title: 'Published Page', slug: 'published-page');

        await f.ctrl.publishCloudflare('production');
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.succeeded,
        );

        f.server.mutationRequests.clear();
        await f.ctrl.publishCloudflare('production');

        expect(f.cloudflare.publishCalls, 2);
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.unchanged,
        );
        expect(f.ctrl.postPublishBackupResult?.uploadedFiles, 0);
        expect(f.server.mutationRequests, isEmpty);
      },
    );

    test(
      'every supported host backs up after publishing through the shared path',
      () async {
        for (final host in [
          'cloudflare-pages',
          'github-pages',
          'arvan-cloud',
          'ftp',
        ]) {
          final f = await fixture();
          addTearDown(f.ctrl.dispose);
          f.ctrl.createPage(title: 'Host Page', slug: 'host-page');

          switch (host) {
            case 'github-pages':
              await f.ctrl.publishGitHub(repoName: 'arash/my-studio');
              expect(f.gitHubPages.publishCalls, 1, reason: host);
            case 'arvan-cloud':
              await f.ctrl.publishArvan();
              expect(f.arvan.publishCalls, 1, reason: host);
            case 'ftp':
              await f.ctrl.publishFtp();
              expect(f.ftp.publishCalls, 1, reason: host);
            default:
              await f.ctrl.publishCloudflare('production');
              expect(f.cloudflare.publishCalls, 1, reason: host);
          }

          expect(f.ctrl.lastPublishResult?.providerId, host, reason: host);
          expect(
            f.ctrl.postPublishBackupStatus,
            PostPublishBackupStatus.succeeded,
            reason: host,
          );
          expect(f.ctrl.publishError, isNull, reason: host);
          expect(backedUpContent(f), contains('Host Page'), reason: host);
        }
      },
    );

    test(
      'post-publish backup still refuses to overwrite protected theme source files (#12)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final server = _FakeGitHubRepoServer();
        final marker = Uint8List.fromList(utf8.encode('{"sourceMarker":true}'));
        server.seedFiles({
          'theme.json': Uint8List.fromList(
            utf8.encode(
              jsonEncode({
                'id': 'collide-theme',
                'name': 'Collide Theme',
                'version': '1.0.0',
                'studioContractVersion': '1',
              }),
            ),
          ),
          'hugo.toml': Uint8List.fromList(utf8.encode("baseURL = '/'\n")),
          'layouts/index.html': Uint8List.fromList(
            utf8.encode('<html>Collide Theme</html>'),
          ),
          'backup/studio-content.json': marker,
        });
        final httpClient = server.createClient();
        final store = OfflineStore();
        final cloudflare = _StubCloudflareApi(
          httpClient: httpClient,
          store: store,
        );
        final ctrl = StudioController(
          store: store,
          mediaService: OfflineMediaService(store),
          api: cloudflare,
          publishing: PublishingController(
            api: cloudflare,
            gitHub: _StubGitHubPagesPublisher(
              httpClient: httpClient,
              secretStore: _MemorySecretStore(),
            ),
          ),
        );
        addTearDown(ctrl.dispose);
        await ctrl.init();
        await ctrl.initializeSite('new-site', siteName: 'Overlap Studio');
        await ctrl.connectGitHub(
          token: 'gho_synthetic_oauth_token',
          repoName: 'arash/my-studio',
        );
        await ctrl.importThemeFromGitHub(repoFullName: 'arash/my-studio');
        expect(ctrl.gitHubBackupRepositoryName, 'arash/my-studio');
        server.mutationRequests.clear();

        await ctrl.publishCloudflare('production');

        expect(cloudflare.publishCalls, 1);
        expect(ctrl.lastPublishResult?.providerId, 'cloudflare-pages');
        expect(ctrl.postPublishBackupStatus, PostPublishBackupStatus.failed);
        expect(ctrl.postPublishBackupError, contains('theme source'));
        expect(server.mutationRequests, isEmpty);
        expect(server.blobsByPath['backup/studio-content.json'], marker);
      },
    );

    testWidgets(
      'PublishScreen shows backup result separately with a backup-only retry',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 960);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        final f = await fixture();
        addTearDown(f.ctrl.dispose);
        f.ctrl.createPage(title: 'Published Page', slug: 'published-page');
        f.server.denyNextBlobCreate = true;
        await f.ctrl.publishCloudflare('production');
        expect(f.ctrl.postPublishBackupStatus, PostPublishBackupStatus.failed);

        await tester.pumpWidget(StudioAdminApp(controller: f.ctrl));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Publish').first);
        await tester.pumpAndSettle();

        final section = find.byKey(
          const ValueKey('post_publish_backup_result'),
        );
        await tester.ensureVisible(section);
        await tester.pumpAndSettle();
        expect(section, findsOneWidget);
        expect(find.textContaining('Private GitHub Backup'), findsWidgets);
        expect(find.textContaining('Grant push access'), findsWidgets);

        final retry = find.byKey(
          const ValueKey('post_publish_backup_retry_btn'),
        );
        expect(retry, findsOneWidget);
        await tester.ensureVisible(retry);
        await tester.pumpAndSettle();
        await tester.tap(retry);
        await tester.pumpAndSettle();

        expect(
          f.cloudflare.publishCalls,
          1,
          reason: 'UI retry must not republish',
        );
        expect(
          f.ctrl.postPublishBackupStatus,
          PostPublishBackupStatus.succeeded,
        );
        expect(backedUpContent(f), contains('Published Page'));
        expect(
          find.byKey(const ValueKey('post_publish_backup_retry_btn')),
          findsNothing,
        );
      },
    );
  });
}
