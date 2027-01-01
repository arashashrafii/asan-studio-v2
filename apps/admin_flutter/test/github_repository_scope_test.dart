import 'dart:async';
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
                {'id': 1, 'repository_selection': 'all'},
              ],
            });
          }
          if (request.url.path.startsWith('/user/installations/') &&
              request.url.path.endsWith('/repositories')) {
            return _json({'total_count': 0, 'repositories': <Object>[]});
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      expect(await publisher.listUserRepositories(), isEmpty);
      expect(publisher.repositoryWarning, isNull);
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
          if (request.url.path.startsWith('/user/installations/') &&
              request.url.path.endsWith('/repositories')) {
            return _json({'total_count': 0, 'repositories': <Object>[]});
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
    var managementUrl =
        'https://github.com.evil.example/settings/installations/17';
    final publisher = GitHubPagesPublisher(
      httpClient: MockClient((request) async {
        if (request.url.path == '/user') return _json({'login': 'test-owner'});
        if (request.url.path == '/user/repos') return _json(<Object>[]);
        if (request.url.path == '/user/installations') {
          return _json({
            'total_count': 1,
            'installations': [
              {
                'id': 17,
                'account': {'login': 'test-org', 'type': 'Organization'},
                'repository_selection': 'selected',
                'html_url': managementUrl,
              },
            ],
          });
        }
        if (request.url.path.startsWith('/user/installations/') &&
            request.url.path.endsWith('/repositories')) {
          return _json({'total_count': 0, 'repositories': <Object>[]});
        }
        return _json({'message': 'Not found'});
      }),
      secretStore: _MemorySecretStore(),
    );

    await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
    expect(await publisher.listUserRepositories(), isEmpty);
    expect(publisher.repositoryWarning, 'app_repository_access');
    expect(
      publisher.gitHubAppManageUrl(17),
      'https://github.com/settings/installations/17',
    );
    managementUrl =
        'https://github.com/organizations/test-org/settings/installations/17';
    await publisher.listUserRepositories();
    expect(publisher.gitHubAppManageUrl(17), managementUrl);
  });

  test(
    'GitHub App reports installation permission lookup failures safely',
    () async {
      final publisher = GitHubPagesPublisher(
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') {
            return _json({'login': 'test-owner'});
          }
          if (request.url.path == '/user/installations') {
            return http.Response(
              jsonEncode({'message': 'Resource not accessible by integration'}),
              403,
              headers: {'content-type': 'application/json'},
            );
          }
          if (request.url.path.startsWith('/user/installations/') &&
              request.url.path.endsWith('/repositories')) {
            return _json({'total_count': 0, 'repositories': <Object>[]});
          }
          return _json({'message': 'Not found'});
        }),
        secretStore: _MemorySecretStore(),
      );

      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      final repos = await publisher.listUserRepositories();
      expect(repos, isEmpty);
      expect(publisher.repositoryWarning, 'app_installation_unverified');
    },
  );

  test('late installation results cannot replace another account', () async {
    final started = Completer<void>();
    final late = Completer<http.Response>();
    final publisher = GitHubPagesPublisher(
      secretStore: _MemorySecretStore(),
      httpClient: MockClient((request) async {
        final first = request.headers['Authorization'] == 'Bearer ghu_first';
        switch (request.url.path) {
          case '/user':
            return _json({'login': first ? 'first' : 'second'});
          case '/user/installations':
            if (first) {
              started.complete();
              return late.future;
            }
            return _json({'installations': []});
          default:
            fail('Unexpected request to ${request.url.path}');
        }
      }),
    );
    await publisher.connect(token: 'ghu_first');
    final oldList = publisher.listUserRepositories();
    await started.future;
    await publisher.connect(token: 'ghu_second');
    expect(await publisher.listUserRepositories(), isEmpty);
    late.complete(
      _json({
        'installations': [
          {'id': 14},
        ],
      }),
    );
    await expectLater(oldList, throwsA(isA<ApiException>()));
    expect(publisher.gitHubInstallations, isEmpty);
    expect(publisher.repositoryWarning, 'app_not_installed');
    expect((await publisher.loadStatus()).username, 'second');
  });

  test(
    'skips suspended installations and preserves grants during pending approval',
    () async {
      final publisher = GitHubPagesPublisher(
        secretStore: _MemorySecretStore(),
        httpClient: MockClient((request) async {
          switch (request.url.path) {
            case '/user':
              return _json({'login': 'user'});
            case '/user/installations':
              return _json({
                'installations': [
                  {'id': 1, 'suspended_at': '2026-01-01'},
                  {
                    'id': 2,
                    'account': {'type': 'Organization', 'login': 'org'},
                  },
                  {'id': 3},
                ],
              });
            case '/user/installations/2/repositories':
              return http.Response(
                jsonEncode({
                  'message': 'Pending approval by organization owner',
                }),
                403,
              );
            case '/user/installations/3/repositories':
              final first = request.url.queryParameters['page'] == '1';
              return _json(
                {
                  'repositories': [
                    {'full_name': first ? 'user/a' : 'user/b'},
                  ],
                },
                headers: first
                    ? {
                        'link':
                            '<https://api.github.com/user/installations/3/repositories?page=2>; rel="next"',
                      }
                    : {},
              );
            default:
              fail('Unexpected request to ${request.url.path}');
          }
        }),
      );
      await publisher.connect(token: 'ghu_test');
      expect((await publisher.listUserRepositories()).map((r) => r.fullName), [
        'user/a',
        'user/b',
      ]);
      expect(publisher.repositoryWarning, contains('app_pending_org_approval'));
      expect(publisher.repositoryWarning, contains('app_repository_access'));
    },
  );

  test(
    'GitHub App installation outages never fall back to user repositories',
    () async {
      final publisher = GitHubPagesPublisher(
        secretStore: _MemorySecretStore(),
        httpClient: MockClient((request) async {
          if (request.url.path == '/user') return _json({'login': 'user'});
          expect(request.url.path, '/user/installations');
          return http.Response('unavailable', 503);
        }),
      );
      await publisher.connect(token: 'ghu_test');
      await expectLater(
        publisher.listUserRepositories(),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'HTTP status', 503),
        ),
      );
    },
  );

  test(
    'paginates personal and organization grants and deduplicates IDs',
    () async {
      final publisher = GitHubPagesPublisher(
        secretStore: _MemorySecretStore(),
        httpClient: MockClient((request) async {
          final page = request.url.queryParameters['page'];
          switch (request.url.path) {
            case '/user':
              return _json({'login': 'test-owner'});
            case '/user/repos':
              return _json([]);
            case '/user/installations':
              return _json({
                'total_count': 2,
                'installations': [
                  if (page == '1')
                    {'id': 1, 'repository_selection': 'all'}
                  else
                    {
                      'id': 2,
                      'repository_selection': 'selected',
                      'account': {'login': 'test-org', 'type': 'Organization'},
                    },
                ],
              });
            case '/user/installations/1/repositories':
              return _json({
                'total_count': 2,
                'repositories': [
                  if (page == '1')
                    {
                      'id': 10,
                      'full_name': 'test-owner/private',
                      'private': true,
                    }
                  else
                    {'id': 11, 'full_name': 'test-owner/public'},
                ],
              });
            case '/user/installations/2/repositories':
              return _json({
                'repositories': [
                  {
                    'id': 10,
                    'full_name': 'test-owner/private',
                    'private': true,
                  },
                  {'id': 12, 'full_name': 'test-org/theme'},
                ],
              });
            default:
              throw StateError('Unexpected endpoint: ${request.url.path}');
          }
        }),
      );
      await publisher.connect(token: 'ghu_test-user-token', authMode: 'oauth');
      final repos = await publisher.listUserRepositories();
      expect(repos.map((repo) => repo.id), [10, 11, 12]);
      expect(repos.first.isPrivate, isTrue);
      expect(publisher.gitHubInstallations.last.isOrganization, isTrue);
    },
  );

  test('repository-list refresh preserves status and safe permission category', () async {
    var failList = false;
    final publisher = GitHubPagesPublisher(
      httpClient: MockClient((request) async {
        if (request.url.path == '/user') {
          return _json({'login': 'test-owner'});
        }
        if (request.url.path == '/user/repos') {
          if (!failList) return _json(<Object>[]);
          return http.Response(
            jsonEncode({'message': 'Resource not accessible by integration synthetic-secret'}),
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
              'Resource not accessible on GitHub.',
            ),
      ),
    );
  });
}
