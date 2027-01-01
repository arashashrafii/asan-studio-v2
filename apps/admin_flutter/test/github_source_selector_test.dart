import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:asan_studio/core/i18n/locales/en.dart';
import 'package:asan_studio/screens/publish_screen.dart';
import 'package:asan_studio/screens/setup_screen.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_oauth_service.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/widgets/github_connection_controls.dart';
import 'package:asan_studio/widgets/github_source_selector.dart';
import 'package:asan_studio/widgets/github_sync_panel.dart';
import 'package:asan_studio/widgets/theme_import_dialog.dart';

class _MemorySecretStore implements HostSecretStore {
  final Map<String, String> _values = {};

  @override
  Future<void> deleteSecret(String key) async => _values.remove(key);

  @override
  Future<String?> readSecret(String key) async => _values[key];

  @override
  Future<void> writeSecret(String key, String value) async =>
      _values[key] = value;
}

class _FakeGitHubOAuthBridge implements GitHubOAuthBridge {
  final _incoming = StreamController<String>.broadcast();
  String? _pending;

  @override
  Stream<String> get incomingCallbacks => _incoming.stream;

  @override
  void prepareAuthorization() {}

  @override
  Future<String?> readPending() async => _pending;

  @override
  Future<void> writePending(String value) async => _pending = value;

  @override
  Future<void> deletePending() async => _pending = null;

  @override
  Future<String> launchAuthorization({
    required String authUrl,
    required String expectedState,
  }) async => throw StateError('not used in tests');

  @override
  Future<String?> takePendingCallback() async => null;
}

/// GitHub REST stub for legacy and installation-scoped repository discovery.
class _FakeGitHubApi {
  String owner = 'arash';
  final installations = <int, String>{};
  Completer<void>? delayNextListing;
  int installationCalls = 0;
  final List<Map<String, dynamic>> repos = [
    {
      'full_name': 'arash/public-site',
      'name': 'public-site',
      'private': false,
      'permissions': {'push': true},
      'default_branch': 'main',
      'owner': {'login': 'arash'},
    },
    {
      'full_name': 'arash/private-theme',
      'name': 'private-theme',
      'private': true,
      'permissions': {'push': true},
      'default_branch': 'trunk',
      'owner': {'login': 'arash'},
    },
  ];
  bool failList = false;
  bool failDnsList = false;
  int listFailureStatus = 500;
  int listCalls = 0;
  final List<Map<String, dynamic>> created = [];

  MockClient createClient() {
    return MockClient((req) async {
      final path = req.url.path;
      final method = req.method.toUpperCase();
      if (method == 'GET' && path == '/user') {
        return http.Response(jsonEncode({'login': owner}), 200);
      }
      if (method == 'GET' && path == '/user/installations') {
        installationCalls++;
        return http.Response(
          jsonEncode({
            'total_count': installations.length,
            'installations': [
              for (final entry in installations.entries)
                {
                  'id': entry.key,
                  'account': {
                    'login': entry.value,
                    'type': entry.value == owner ? 'User' : 'Organization',
                  },
                  'repository_selection': 'selected',
                },
            ],
          }),
          200,
        );
      }
      final installation = RegExp(
        r'^/user/installations/(\d+)/repositories$',
      ).firstMatch(path);
      if (method == 'GET' && installation != null) {
        final login = installations[int.parse(installation.group(1)!)];
        final visible = repos
            .where((repo) => repo['owner']['login'] == login)
            .toList();
        final response = http.Response(
          jsonEncode({'total_count': visible.length, 'repositories': visible}),
          200,
        );
        final delay = delayNextListing;
        delayNextListing = null;
        if (delay != null) await delay.future;
        return response;
      }
      if (method == 'GET' && path == '/user/repos') {
        listCalls++;
        if (failDnsList) {
          throw http.ClientException(
            'Failed host lookup: api.github.com synthetic-secret',
            req.url,
          );
        }
        if (failList) {
          return http.Response(
            jsonEncode({
              'message': listFailureStatus == 403
                  ? 'Resource not accessible'
                  : 'Server exploded',
            }),
            listFailureStatus,
          );
        }
        return http.Response(jsonEncode(repos), 200);
      }
      if (method == 'POST' &&
          (path == '/user/repos' || path == '/orgs/$owner/repos')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        final repo = {
          'full_name': '$owner/${body['name']}',
          'name': body['name'],
          'private': body['private'] == true,
          'permissions': {'push': true},
          'default_branch': 'main',
          'owner': {'login': owner},
        };
        created.add(repo);
        repos.add(repo);
        return http.Response(jsonEncode(repo), 201);
      }
      final match = RegExp(r'^/repos/([^/]+)/([^/]+)$').firstMatch(path);
      if (method == 'GET' && match != null) {
        final full = '${match.group(1)}/${match.group(2)}';
        final repo = repos.where((r) => r['full_name'] == full).firstOrNull;
        if (repo == null) {
          return http.Response(jsonEncode({'message': 'Not Found'}), 404);
        }
        return http.Response(jsonEncode(repo), 200);
      }
      return http.Response(
        jsonEncode({'message': 'Unhandled $method $path'}),
        404,
      );
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('publish prefers a connected account-owned theme source', () {
    expect(
      resolveGitHubPagesInitialTarget(
        account: ' SaraRahanjam ',
        savedTarget: 'sararahanjam/older-site',
        themeSource: 'SaraRahanjam/my-theme',
        siteTarget: 'sararahanjam/new-site',
      ),
      'SaraRahanjam/my-theme',
    );
    expect(
      resolveGitHubPagesInitialTarget(
        account: 'sararahanjam',
        savedTarget: 'sararahanjam/older-site',
        themeSource: 'someone-else/my-theme',
        siteTarget: 'sararahanjam/new-site',
      ),
      'sararahanjam/older-site',
    );
  });

  Future<StudioController> createController(
    _FakeGitHubApi server, {
    String? repoName = 'arash/public-site',
    String token = 'gho_synthetic_oauth_token',
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final httpClient = server.createClient();
    final api = StudioApiClient(httpClient: httpClient, store: store);
    final publisher = GitHubPagesPublisher(
      httpClient: httpClient,
      secretStore: _MemorySecretStore(),
    );
    final controller = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: api,
      publishing: PublishingController(
        api: api,
        gitHub: publisher,
        gitHubOAuth: GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          bridge: _FakeGitHubOAuthBridge(),
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
      ),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'Selector Studio');
    await controller.connectGitHub(token: token, repoName: repoName);
    return controller;
  }

  Future<void> pumpSelector(
    WidgetTester tester,
    StudioController controller, {
    ValueChanged<String>? onRepoChanged,
    bool privateOnly = false,
    bool requirePushAccess = false,
    String? selectedRepo,
    bool showCreateForm = true,
    GitHubSourceSelectorConfig? config,
    String? themeSourceRepo,
    int selectionRevision = 0,
  }) async {
    tester.view.physicalSize = const Size(1100, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      StudioLocalizationScope(
        localizations: controller.l10n,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: GitHubSourceSelector(
                controller: controller,
                selectedRepo: selectedRepo,
                privateOnly: privateOnly,
                requirePushAccess: requirePushAccess,
                showCreateForm: showCreateForm,
                config: config,
                themeSourceRepo: themeSourceRepo,
                selectionRevision: selectionRevision,
                onRepoChanged: onRepoChanged,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'setup and backup presets follow their distinct repository workflows',
    () {
      const presets = {
        'themeSource': GitHubSourceSelectorConfig.themeSource,
        'backupDestination': GitHubSourceSelectorConfig.backupDestination,
      };
      for (final entry in presets.entries) {
        final config = entry.value;
        expect(config.autoSelectFirst, isFalse, reason: entry.key);
        expect(config.hintKey, isNotNull, reason: entry.key);
        expect(config.emptyStateKey, isNotNull, reason: entry.key);
      }
      expect(GitHubSourceSelectorConfig.themeSource.showCreateForm, isTrue);
      expect(GitHubSourceSelectorConfig.themeSource.privateOnly, isFalse);
      expect(
        GitHubSourceSelectorConfig.backupDestination.showCreateForm,
        isFalse,
      );
      expect(
        GitHubSourceSelectorConfig.backupDestination.allowCreateFormToggle,
        isTrue,
      );
      expect(GitHubSourceSelectorConfig.backupDestination.privateOnly, isTrue);
      expect(
        GitHubSourceSelectorConfig.backupDestination.requirePushAccess,
        isTrue,
      );
      expect(
        GitHubSourceSelectorConfig.themeSource.hintKey,
        'setup.githubSourceSubtitle',
      );
      expect(
        GitHubSourceSelectorConfig.backupDestination.hintKey,
        'github.backupDestinationHint',
      );
      // Preset keys must exist, otherwise the hint/empty state would silently
      // fall back to English (or nothing) in every locale.
      for (final config in presets.values) {
        expect(enStrings.containsKey(config.hintKey), isTrue);
        expect(enStrings.containsKey(config.emptyStateKey), isTrue);
      }
    },
  );

  testWidgets('config preset renders hint and create form; explicit args win', (
    tester,
  ) async {
    final server = _FakeGitHubApi();
    final controller = await createController(server);
    await pumpSelector(
      tester,
      controller,
      config: GitHubSourceSelectorConfig.themeSource,
    );

    expect(
      find.text(
        'Pick one of your repositories (private or public) to import its theme.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('github_source_name_input')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('github_source_create_btn')),
      findsOneWidget,
    );

    // An explicit argument overrides the preset (read-only contexts).
    await pumpSelector(
      tester,
      controller,
      config: GitHubSourceSelectorConfig.themeSource,
      showCreateForm: false,
    );
    expect(
      find.byKey(const ValueKey('github_source_name_input')),
      findsNothing,
    );
  });

  testWidgets('lists every repository with private badge and default branch', (
    tester,
  ) async {
    final server = _FakeGitHubApi();
    final controller = await createController(server);
    await pumpSelector(
      tester,
      controller,
      onRepoChanged: (repo) =>
          unawaited(controller.selectGitHubRepository(repo)),
    );

    expect(
      find.byKey(const ValueKey('github_source_dropdown')),
      findsOneWidget,
    );
    // Auto-selected first repo is reported back to the caller.
    expect(controller.gitHubStatus?.repoName, 'arash/public-site');

    await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
    await tester.pumpAndSettle();

    expect(find.text('arash/public-site'), findsWidgets);
    expect(find.text('arash/private-theme'), findsWidgets);
    // Private badge for the private repo; public badge for the public one.
    expect(find.text('Private'), findsWidgets);
    expect(find.text('Public'), findsWidgets);
    // Default branch of the private repo is shown.
    expect(find.text('trunk'), findsWidgets);

    await tester.tap(find.text('arash/private-theme').last);
    await tester.pumpAndSettle();
    expect(controller.gitHubStatus?.repoName, 'arash/private-theme');
  });

  testWidgets(
    'returning from GitHub discovers personal and organization grants',
    (tester) async {
      final server = _FakeGitHubApi();
      final controller = await createController(
        server,
        token: 'ghu_test',
        repoName: null,
      );
      await pumpSelector(tester, controller);
      expect(
        find.byKey(const ValueKey('github_grant_access_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('github_manage_access_btn')),
        findsNothing,
      );
      expect(controller.gitHubRepositoryWarning, 'app_not_installed');
      final before = server.installationCalls;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      server.installations.addAll({11: 'arash', 22: 'team'});
      server.repos.add({
        'full_name': 'team/design',
        'name': 'design',
        'owner': {'login': 'team', 'type': 'Organization'},
        'private': true,
        'permissions': {'push': false},
      });
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(server.installationCalls, greaterThan(before));
      expect(
        find.byKey(const ValueKey('github_manage_access_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('github_manage_access_btn_22')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('team/design'), findsWidgets);
      expect(find.text('arash/private-theme'), findsWidgets);
    },
  );

  testWidgets(
    'search matches owner/repo without changing the selection until picked',
    (tester) async {
      final server = _FakeGitHubApi()..installations[11] = 'arash';
      final controller = await createController(server, token: 'ghu_test');
      final reported = <String>[];
      await pumpSelector(
        tester,
        controller,
        config: GitHubSourceSelectorConfig.themeSource,
        onRepoChanged: reported.add,
      );
      final search = find.widgetWithText(
        TextField,
        enStrings['publish.ghSearchReposHint']!,
      );
      await tester.enterText(search, '  ASH/PRIVATE  ');
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('arash/public-site'), findsNothing);
      await tester.tap(find.text('arash/private-theme').last);
      await tester.pumpAndSettle();
      expect(reported, ['arash/private-theme']);
    },
  );

  testWidgets(
    'late installation results cannot restore a previous account selection',
    (tester) async {
      final server = _FakeGitHubApi()..installations[11] = 'arash';
      final controller = await createController(server, token: 'ghu_test');
      await pumpSelector(
        tester,
        controller,
        selectedRepo: 'arash/private-theme',
      );
      final delay = Completer<void>();
      server.delayNextListing = delay;
      await tester.tap(find.byKey(const ValueKey('github_source_refresh_btn')));
      await tester.pump();
      expect(server.delayNextListing, isNull);
      server.owner = 'other';
      server.installations
        ..clear()
        ..[33] = 'other';
      server.repos.add({
        'full_name': 'other/fresh',
        'name': 'fresh',
        'private': true,
        'owner': {'login': 'other'},
        'permissions': {'push': true},
      });
      await controller.connectGitHub(
        token: 'ghu_other',
        repoName: 'other/fresh',
      );
      await tester.pump();
      delay.complete();
      await tester.pumpAndSettle();
      expect(controller.gitHubInstallations.single.accountLogin, 'other');
      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('other/fresh'), findsWidgets);
      expect(find.text('arash/private-theme'), findsNothing);
      expect(find.text('arash/public-site'), findsNothing);
    },
  );

  testWidgets('saved and theme defaults cannot bypass backup permissions', (
    tester,
  ) async {
    final server = _FakeGitHubApi()..installations[11] = 'arash';
    server.repos.add({
      'full_name': 'arash/read-only',
      'name': 'read-only',
      'owner': {'login': 'arash'},
      'private': true,
      'permissions': {'push': false},
    });
    final controller = await createController(server, token: 'ghu_test');
    await pumpSelector(
      tester,
      controller,
      privateOnly: true,
      requirePushAccess: true,
      selectedRepo: 'arash/read-only',
      themeSourceRepo: 'arash/public-site',
    );
    await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('arash/private-theme'), findsWidgets);
    expect(find.text('arash/read-only'), findsNothing);
    expect(find.text('arash/public-site'), findsNothing);
  });

  testWidgets('create form creates a repository and updates the selection', (
    tester,
  ) async {
    final server = _FakeGitHubApi();
    final controller = await createController(server);
    final reported = <String>[];
    await pumpSelector(
      tester,
      controller,
      onRepoChanged: reported.add,
      selectedRepo: 'arash/public-site',
    );

    await tester.enterText(
      find.byKey(const ValueKey('github_source_name_input')),
      'fresh-source',
    );
    await tester.tap(find.byKey(const ValueKey('github_source_create_btn')));
    await tester.pumpAndSettle();

    expect(server.created, hasLength(1));
    expect(server.created.single['name'], 'fresh-source');
    expect(server.created.single['private'], isFalse);
    expect(reported, contains('arash/fresh-source'));
    expect(controller.gitHubStatus?.repoName, 'arash/fresh-source');
    expect(
      find.text('Repository "arash/fresh-source" created and selected.'),
      findsOneWidget,
    );
  });

  testWidgets('refresh reloads the repository list', (tester) async {
    final server = _FakeGitHubApi();
    final controller = await createController(server);
    await pumpSelector(tester, controller);
    final callsBefore = server.listCalls;

    server.repos.add({
      'full_name': 'arash/added-later',
      'name': 'added-later',
      'private': false,
      'permissions': {'push': true},
      'default_branch': 'main',
      'owner': {'login': 'arash'},
    });

    await tester.tap(find.byKey(const ValueKey('github_source_refresh_btn')));
    await tester.pumpAndSettle();

    expect(server.listCalls, greaterThan(callsBefore));
    await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('arash/added-later'), findsWidgets);
  });

  testWidgets('shows an error state with retry when listing fails', (
    tester,
  ) async {
    final server = _FakeGitHubApi()..failList = true;
    final controller = await createController(server);
    await pumpSelector(tester, controller);

    final message = controller.l10n.tf('github.repositoryHttpError', {
      'status': 500,
    });
    expect(find.text(message), findsOneWidget);
    expect(find.textContaining('Server exploded'), findsNothing);
    expect(
      find.byKey(const ValueKey('github_source_retry_btn')),
      findsOneWidget,
    );

    server.failList = false;
    await tester.tap(find.byKey(const ValueKey('github_source_retry_btn')));
    await tester.pumpAndSettle();
    expect(find.text(message), findsNothing);
    await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('arash/private-theme'), findsWidgets);
  });

  testWidgets(
    'repository listing DNS failure keeps sign-in and retries safely',
    (tester) async {
      final server = _FakeGitHubApi();
      final controller = await createController(server);
      server.failDnsList = true;
      await pumpSelector(tester, controller);
      final message = controller.l10n.t('github.repositoryDnsError');
      expect(find.text(message), findsOneWidget);
      expect(find.textContaining('synthetic-secret'), findsNothing);
      expect(find.textContaining('ClientException'), findsNothing);
      expect(controller.isGitHubConnected, isTrue);
      server.failDnsList = false;
      await tester.tap(find.byKey(const ValueKey('github_source_retry_btn')));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
      expect(controller.isGitHubConnected, isTrue);
      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('arash/private-theme'), findsWidgets);
    },
  );

  testWidgets(
    'private-only mode filters the dropdown for backup destinations',
    (tester) async {
      final server = _FakeGitHubApi();
      final controller = await createController(server);
      final reported = <String>[];
      await pumpSelector(
        tester,
        controller,
        privateOnly: true,
        requirePushAccess: true,
        onRepoChanged: reported.add,
      );

      // Never auto-selects in private-only mode: empty means "not configured".
      expect(reported, isEmpty);
      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('arash/private-theme'), findsWidgets);
      expect(find.text('arash/public-site'), findsNothing);

      await tester.tap(find.text('arash/private-theme').last);
      await tester.pumpAndSettle();
      expect(reported, ['arash/private-theme']);
    },
  );

  testWidgets(
    'theme source is always listed and badged even outside the account',
    (tester) async {
      final server = _FakeGitHubApi();
      final controller = await createController(server);
      await pumpSelector(
        tester,
        controller,
        selectedRepo: 'someone-else/theme-origin',
        themeSourceRepo: 'someone-else/theme-origin',
      );

      await tester.tap(find.byKey(const ValueKey('github_source_dropdown')));
      await tester.pumpAndSettle();

      expect(find.text('someone-else/theme-origin'), findsWidgets);
      expect(
        find.byKey(const ValueKey('github_source_theme_source_badge')),
        findsWidgets,
      );
      expect(find.text('Theme source'), findsWidgets);
    },
  );

  testWidgets(
    'setup lists all repositories, offers the create form, and enables import on selection',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FakeGitHubApi();
      final controller = await createController(server);

      await tester.pumpWidget(
        StudioLocalizationScope(
          localizations: controller.l10n,
          child: MaterialApp(home: SetupScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('setup_github_repo_dropdown')),
        findsOneWidget,
      );
      // Issue #33: the setup form offers creating a source too, like
      // Settings, and explains itself.
      expect(
        find.byKey(const ValueKey('setup_github_new_repo_input')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('setup_github_create_repo_btn')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('setup_github_private_toggle')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Pick one of your repositories (private or public) to import its theme.',
        ),
        findsOneWidget,
      );
      // The advanced import dialog entry stays available.
      expect(
        find.byKey(const ValueKey('setup_import_theme_btn')),
        findsOneWidget,
      );

      FilledButton importButton() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('setup_github_import_theme_btn')),
      );
      expect(importButton().onPressed, isNull);

      await tester.tap(
        find.byKey(const ValueKey('setup_github_repo_dropdown')),
      );
      await tester.pumpAndSettle();
      expect(find.text('arash/public-site'), findsWidgets);
      expect(find.text('arash/private-theme'), findsWidgets);
      // Private and public repositories carry their visibility badge.
      expect(find.text('Private'), findsWidgets);
      expect(find.text('Public'), findsWidgets);

      await tester.tap(find.text('arash/private-theme').last);
      await tester.pumpAndSettle();
      expect(importButton().onPressed, isNotNull);
    },
  );

  testWidgets(
    'setup create form updates the selection and can create a public repository',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FakeGitHubApi();
      final controller = await createController(server);

      await tester.pumpWidget(
        StudioLocalizationScope(
          localizations: controller.l10n,
          child: MaterialApp(home: SetupScreen(controller: controller)),
        ),
      );
      await tester.pumpAndSettle();

      FilledButton importButton() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('setup_github_import_theme_btn')),
      );
      expect(importButton().onPressed, isNull);

      // Private is the default for a theme source, but the user can switch.
      final toggle = find.byKey(const ValueKey('setup_github_private_toggle'));
      expect(tester.widget<Switch>(toggle).value, isTrue);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(toggle).value, isFalse);

      await tester.enterText(
        find.byKey(const ValueKey('setup_github_new_repo_input')),
        'setup-public-theme',
      );
      await tester.tap(
        find.byKey(const ValueKey('setup_github_create_repo_btn')),
      );
      await tester.pumpAndSettle();

      expect(server.created, hasLength(1));
      expect(server.created.single['name'], 'setup-public-theme');
      expect(server.created.single['private'], isFalse);
      expect(
        find.text(
          'Repository "arash/setup-public-theme" created and selected.',
        ),
        findsOneWidget,
      );
      // Creating a repo updates the selection, so importing is now possible.
      expect(importButton().onPressed, isNotNull);
    },
  );

  testWidgets(
    'backup dialog lists private writable repositories and collapses create form',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FakeGitHubApi();
      final controller = await createController(server);

      await tester.pumpWidget(
        StudioLocalizationScope(
          localizations: controller.l10n,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showGitHubBackupDialog(context, controller),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('github_backup_dialog')),
        findsOneWidget,
      );
      // The form starts with existing eligible repositories. Create stays
      // available behind an explicit button and defaults to private.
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
      // Public repositories cannot be backup destinations.
      expect(find.text('arash/public-site'), findsNothing);
      expect(find.text('arash/private-theme'), findsWidgets);

      await tester.tap(find.text('arash/private-theme').last);
      await tester.pumpAndSettle();
      expect(controller.gitHubBackupRepositoryName, 'arash/private-theme');

      await tester.tap(
        find.byKey(const ValueKey('github_source_show_create_form_btn')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('gh_backup_create_repo_btn')),
        findsOneWidget,
      );
      expect(
        tester
            .widget<Switch>(
              find.byKey(const ValueKey('gh_backup_private_toggle')),
            )
            .value,
        isTrue,
      );
    },
  );

  testWidgets(
    'backup dialog shows a localized empty state when there are no repositories',
    (tester) async {
      tester.view.physicalSize = const Size(1100, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final server = _FakeGitHubApi()..repos.clear();
      final controller = await createController(server);

      await tester.pumpWidget(
        StudioLocalizationScope(
          localizations: controller.l10n,
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showGitHubBackupDialog(context, controller),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'No repositories found for this account. Create a private repository below to back up your site.',
        ),
        findsOneWidget,
      );
    },
  );

  Future<void> pumpPublish(
    WidgetTester tester,
    StudioController controller,
  ) async {
    tester.view.physicalSize = const Size(1100, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    controller.selectPublishProvider('github-pages');
    await tester.pumpWidget(
      StudioLocalizationScope(
        localizations: controller.l10n,
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PublishScreen(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final consumer in [
    'Setup',
    'Publish',
    'Theme import',
    'Backup',
    'Sync',
  ]) {
    testWidgets('$consumer uses the shared GitHub form and interactions', (
      tester,
    ) async {
      final server = _FakeGitHubApi();
      final controller = await createController(server);
      if (consumer == 'Publish') {
        await pumpPublish(tester, controller);
      } else {
        tester.view.physicalSize = const Size(1100, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          StudioLocalizationScope(
            localizations: controller.l10n,
            child: MaterialApp(
              home: consumer == 'Setup'
                  ? SetupScreen(controller: controller)
                  : Scaffold(
                      body: Builder(
                        builder: (context) => consumer == 'Sync'
                            ? SingleChildScrollView(
                                child: GitHubSyncPanel(controller: controller),
                              )
                            : TextButton(
                                onPressed: () {
                                  if (consumer == 'Backup') {
                                    showGitHubBackupDialog(context, controller);
                                  } else {
                                    showCustomThemeImportDialog(
                                      context,
                                      controller,
                                    );
                                  }
                                },
                                child: const Text('Open GitHub form'),
                              ),
                      ),
                    ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (consumer == 'Backup' || consumer == 'Theme import') {
          await tester.tap(find.text('Open GitHub form'));
          await tester.pumpAndSettle();
        }
      }

      final selector = find.byType(GitHubSourceSelector);
      expect(selector, findsOneWidget);
      final form = tester.widget<GitHubSourceSelector>(selector);
      Finder within(Finder finder) =>
          find.descendant(of: selector, matching: finder);
      final account = within(find.byType(GitHubAccountPill));
      final dropdown = within(find.byType(DropdownButtonFormField<String>));
      final refresh = within(
        find.byKey(
          form.refreshKey ?? const ValueKey('github_source_refresh_btn'),
        ),
      );
      final create = within(
        find.byKey(
          form.createButtonKey ?? const ValueKey('github_source_create_btn'),
        ),
      );
      final name = within(
        find.byKey(
          form.nameFieldKey ?? const ValueKey('github_source_name_input'),
        ),
      );
      final toggle = within(
        find.byKey(
          form.privateToggleKey ??
              const ValueKey('github_source_private_toggle'),
        ),
      );

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      expect(
        tester.getBottomLeft(account).dy,
        lessThan(tester.getTopLeft(dropdown).dy),
      );
      expect(
        (tester.getCenter(dropdown).dy - tester.getCenter(refresh).dy).abs(),
        lessThan(24),
      );
      await tap(dropdown);
      expect(
        find.byKey(const ValueKey('github_source_badge_arash/private-theme')),
        findsWidgets,
      );
      expect(
        find.text('arash/public-site'),
        consumer == 'Backup' ? findsNothing : findsWidgets,
      );
      await tap(find.text('arash/private-theme').last);
      expect(
        tester.widget<DropdownButtonFormField<String>>(dropdown).initialValue,
        'arash/private-theme',
      );

      final original = server.repos.toList();
      server.repos.clear();
      final listCalls = server.listCalls;
      await tap(refresh);
      expect(server.listCalls, greaterThan(listCalls));
      expect(
        within(
          find.text(
            consumer == 'Backup'
                ? enStrings['githubSource.backupEmpty']!
                : enStrings['githubSource.empty']!,
          ),
        ),
        findsOneWidget,
      );

      server.listFailureStatus = 403;
      server.failList = true;
      await tap(refresh);
      final retry = within(
        find.byKey(const ValueKey('github_source_retry_btn')),
      );
      expect(retry, findsOneWidget);
      server.failList = false;
      server.repos.addAll(original);
      await tap(retry);
      expect(retry, findsNothing);

      if (consumer == 'Backup') {
        await tap(
          within(
            find.byKey(const ValueKey('github_source_show_create_form_btn')),
          ),
        );
      }
      expect(
        tester.getBottomLeft(dropdown).dy,
        lessThan(tester.getTopLeft(name).dy),
      );
      await tester.ensureVisible(name);
      await tester.enterText(name, 'shared-form');
      if (consumer != 'Backup' && tester.widget<Switch>(toggle).value) {
        await tap(toggle);
      }
      await tap(create);
      expect(server.created.single['private'], consumer == 'Backup');
      expect(
        tester.widget<DropdownButtonFormField<String>>(dropdown).initialValue,
        'arash/shared-form',
      );
    });
  }

  testWidgets('publish preselects the theme source when no repository is saved', (
    tester,
  ) async {
    final server = _FakeGitHubApi();
    final controller = await createController(server, repoName: null);
    expect(controller.gitHubStatus?.repoName, isNull);
    await pumpPublish(tester, controller);

    // Bundled theme repository: https://github.com/arashashrafii/asan-starter-theme
    expect(find.text('arashashrafii/asan-starter-theme'), findsWidgets);
    expect(
      find.byKey(const ValueKey('github_source_theme_source_badge')),
      findsWidgets,
    );
  });

  testWidgets(
    'publish keeps a saved repository choice and still lists the theme source',
    (tester) async {
      final server = _FakeGitHubApi();
      final controller = await createController(
        server,
        repoName: 'someone/saved-site',
      );
      expect(controller.gitHubStatus?.repoName, 'someone/saved-site');
      await pumpPublish(tester, controller);

      final field = tester.state<FormFieldState<String>>(
        find.byKey(const ValueKey('github_source_dropdown_inner_0')),
      );
      expect(field.value, 'someone/saved-site');
      await tester.tap(find.byKey(const ValueKey('gh_repo_dropdown')));
      await tester.pumpAndSettle();
      expect(find.text('arashashrafii/asan-starter-theme'), findsWidgets);
    },
  );
}
