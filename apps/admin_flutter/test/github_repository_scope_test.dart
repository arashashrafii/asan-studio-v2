import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';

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

http.Response _json(Object body, {Map<String, String> headers = const {}}) =>
    http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json', ...headers},
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'OAuth repository listing keeps public repositories and warns without repo scope',
    () async {
      var repoListCalls = 0;
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            repoListCalls++;
            return _json(
              repoListCalls == 1
                  ? <Object>[]
                  : <Object>[
                      {
                        'full_name': 'test-owner/public-theme',
                        'name': 'public-theme',
                        'private': false,
                        'default_branch': 'main',
                      },
                    ],
              headers: {
                'x-oauth-scopes': repoListCalls == 1
                    ? 'repo, read:user'
                    : 'read:user',
              },
            );
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'gho_test-user-token', authMode: 'oauth');

      final repos = await publisher.listUserRepositories();
      expect(repos.map((repo) => repo.fullName), ['test-owner/public-theme']);
      expect(publisher.repositoryWarning, 'repo_scope');
      expect(repoListCalls, 2);
    },
  );

  test(
    'OAuth repository listing keeps public and private repos with repo scope',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            return _json(
              [
                {
                  'full_name': 'test-owner/public-theme',
                  'name': 'public-theme',
                  'private': false,
                  'default_branch': 'main',
                },
                {
                  'full_name': 'test-owner/private-theme',
                  'name': 'private-theme',
                  'private': true,
                  'default_branch': 'trunk',
                },
              ],
              headers: {'x-oauth-scopes': 'repo, read:user'},
            );
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'gho_test-user-token', authMode: 'oauth');
      final repos = await publisher.listUserRepositories();

      expect(repos.map((repo) => repo.fullName), [
        'test-owner/public-theme',
        'test-owner/private-theme',
      ]);
      expect(repos.map((repo) => repo.isPrivate), [false, true]);
      expect(publisher.repositoryWarning, isNull);
    },
  );

  test(
    'repository listing warns when GitHub reports an SSO restriction',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            return _json(
              <Object>[],
              headers: {
                'x-oauth-scopes': 'repo, read:user',
                'x-github-sso': 'partial-results; organizations=12345',
              },
            );
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'gho_test-user-token', authMode: 'oauth');
      expect(await publisher.listUserRepositories(), isEmpty);
      expect(publisher.repositoryWarning, 'sso');
    },
  );

  test(
    'GitHub App tokens check installation access instead of OAuth repo scope',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            return _json(<Object>[], headers: {'x-oauth-scopes': ''});
          }
          if (request.url.path == '/user/installations') {
            return _json({
              'total_count': 1,
              'installations': [
                {'repository_selection': 'all'},
              ],
            });
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      expect(await publisher.listUserRepositories(), isEmpty);
      expect(publisher.repositoryWarning, 'app_repository_access');
    },
  );

  test(
    'GitHub App with no account installation reports the actual issue',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            return _json(<Object>[]);
          }
          if (request.url.path == '/user/installations') {
            return _json({'total_count': 0, 'installations': <Object>[]});
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      expect(await publisher.listUserRepositories(), isEmpty);
      expect(publisher.repositoryWarning, 'app_not_installed');
    },
  );

  test('GitHub App with selected repositories explains empty access', () async {
    final publisher = GitHubPagesPublisher(
      httpClient: MockClient((request) async {
        if (request.url.path == '/user') return _json({'login': 'test-owner'});
        if (request.url.path == '/user/repos') return _json(<Object>[]);
        if (request.url.path == '/user/installations') {
          return _json({
            'total_count': 1,
            'installations': [
              {'repository_selection': 'selected'},
            ],
          });
        }
        return _json({'message': 'Not found'});
      }),
      secretStore: _MemorySecretStore(),
    );

    await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
    expect(await publisher.listUserRepositories(), isEmpty);
    expect(publisher.repositoryWarning, 'app_repository_access');
  });

  test(
    'GitHub App reports installation permission lookup failures safely',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/repos') {
            return _json([
              {
                'full_name': 'test-owner/private-theme',
                'name': 'private-theme',
                'private': true,
                'permissions': {'push': false},
                'default_branch': 'main',
              },
            ]);
          }
          if (request.url.path == '/user/installations') {
            return http.Response(
              jsonEncode({'message': 'Resource not accessible by integration'}),
              403,
              headers: {'content-type': 'application/json'},
            );
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      final repos = await publisher.listUserRepositories();
      expect(repos.single.isPrivate, isTrue);
      expect(repos.single.canPush, isFalse);
      expect(publisher.repositoryWarning, 'app_installation_unverified');
    },
  );

  test('repository-list refresh preserves GitHub API errors', () async {
    var failList = false;
    final publisher = GitHubPagesPublisher(
      httpClient: MockClient((request) async {
        if (request.url.path == '/user') {
          return _json({'login': 'test-owner'});
        }
        if (request.url.path == '/user/repos') {
          if (!failList) return _json(<Object>[]);
          return http.Response(
            jsonEncode({'message': 'Resource not accessible by integration'}),
            403,
            headers: {'content-type': 'application/json'},
          );
        }
        return _json({'message': 'Not found'});
      }),
      secretStore: _MemorySecretStore(),
    );

    await publisher.connect(token: 'gho_test-user-token', authMode: 'oauth');
    failList = true;

    await expectLater(
      publisher.listUserRepositories(),
      throwsA(
        isA<ApiException>()
            .having((error) => error.statusCode, 'statusCode', 403)
            .having(
              (error) => error.message,
              'message',
              contains('Resource not accessible'),
            ),
      ),
    );
  });
}
