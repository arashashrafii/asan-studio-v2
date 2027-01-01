import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:asan_studio/core/i18n/studio_localizations.dart';
import 'package:asan_studio/models/theme_config.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_oauth_service.dart';
import 'package:asan_studio/services/github_pages_publisher.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/publishing_controller.dart';
import 'package:asan_studio/state/studio_controller.dart';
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

/// In-memory OAuth bridge so status/pending reads complete on microtasks
/// (the default platform-channel bridge would hang under fake-async).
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

const _signInUnavailableEn =
    "GitHub sign-in isn't available in this build. Public repositories can be imported by typing owner/repo below — no sign-in needed. For private repositories, sign in from a configured build, add a GitHub token in Settings, or use the ZIP tab.";
const _privateRepoAccessEn =
    'Could not access that repository. It may be private, or the owner/repo name may be wrong. Sign in, add a GitHub token in Settings, or check the name and try again.';

String _b64(String content) => base64Encode(utf8.encode(content));

/// Mocked GitHub API for a public theme repo: repo meta + tree + blobs.
/// Records every request so tests can assert no auth header was sent.
MockClient _publicRepoClient(
  List<http.Request> requests, {
  bool withSample = false,
  Future<http.Response?> Function(http.Request)? intercept,
  bool privateFixture = false,
}) {
  final files = {
    'theme.json':
        '{"id":"public-theme","name":"Public Theme","version":"1.0.0","studioContractVersion":"1"}',
    'hugo.toml': "baseURL = '/'\n",
    'layouts/index.html': '<html>Public Theme</html>',
    if (withSample)
      'data/fixture.json': jsonEncode({
        'site': {'name': 'Synthetic repository', 'language': 'en'},
        'pages': [
          {
            'id': 'a',
            'slug': 'about',
            'title': 'About fixture',
            'published': true,
            'blocks': [],
          },
        ],
        'collections': [],
        'items': [],
      }),
  };
  final shas = {
    for (final key in files.keys)
      key: 'sha-${files.keys.toList().indexOf(key)}',
  };
  return MockClient((request) async {
    requests.add(request);
    final injected = await intercept?.call(request);
    if (injected != null) return injected;
    final path = request.url.path;
    if (path == '/repos/public-owner/public-theme') {
      return http.Response(
        jsonEncode({'default_branch': 'main', 'private': privateFixture}),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path == '/repos/public-owner/public-theme/git/trees/main' ||
        path == '/repos/public-owner/public-theme/git/trees/exact-ref') {
      return http.Response(
        jsonEncode({
          'tree': [
            for (final entry in files.entries)
              {
                'path': entry.key,
                'type': 'blob',
                'sha': shas[entry.key],
                'size': utf8.encode(entry.value).length,
              },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    }
    if (path.startsWith('/repos/public-owner/public-theme/git/blobs/')) {
      final sha = path.split('/').last;
      final entry = shas.entries.where((e) => e.value == sha).firstOrNull;
      if (entry != null) {
        return http.Response(
          jsonEncode({
            'encoding': 'base64',
            'content': _b64(files[entry.key]!),
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
    }
    return http.Response(
      jsonEncode({'message': 'Not Found'}),
      404,
      headers: {'content-type': 'application/json'},
    );
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<StudioController> createController({
    required bool oauthConfigured,
    required http.Client gitHubClient,
  }) async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final api = StudioApiClient(
      httpClient: MockClient((_) async => http.Response('[]', 200)),
      store: store,
      localThemeLister: () async => const [bundledAsanStarterTheme],
      hugoBuilder:
          (contentJson, media, {String themeId = 'asan-starter'}) async => {
            'index.html': Uint8List.fromList(
              utf8.encode('<html>$themeId</html>'),
            ),
          },
    );
    final controller = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: api,
      publishing: PublishingController(
        api: api,
        gitHub: GitHubPagesPublisher(
          httpClient: gitHubClient,
          secretStore: _MemorySecretStore(),
        ),
        gitHubOAuth: GitHubOAuthService(
          baseUri: Uri.parse('file:///app/'),
          deviceClientId: oauthConfigured ? 'test-client' : '',
          bridge: _FakeGitHubOAuthBridge(),
          httpClient: MockClient((_) async => http.Response('{}', 404)),
        ),
      ),
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'Import Studio');
    return controller;
  }

  Future<void> openImportDialog(
    WidgetTester tester,
    StudioController controller,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      StudioLocalizationScope(
        localizations: controller.l10n,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showCustomThemeImportDialog(context, controller),
                child: const Text('open-import'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open-import'));
    await tester.pumpAndSettle();
    // Flush real-async platform-channel callbacks (pending-auth read) that
    // fake-async pumping alone may not deliver, then rebuild.
    await tester.runAsync(() async {
      await Future<void>.delayed(Duration.zero);
    });
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('custom_theme_import_dialog')),
      findsOneWidget,
    );
  }

  testWidgets(
    'narrow import dialog uses vertical tabs and safe network message',
    (tester) async {
      final controller = await createController(
        oauthConfigured: true,
        gitHubClient: MockClient((_) async => http.Response('{}', 404)),
      );
      await openImportDialog(tester, controller);
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      controller.publishing.lastError =
          "ClientException: SocketException: Failed host lookup: 'github.com'";
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester
            .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
            .direction,
        Axis.vertical,
      );
      expect(find.textContaining('Could not reach GitHub.'), findsOneWidget);
      expect(find.textContaining('SocketException'), findsNothing);
      expect(find.byKey(const ValueKey('gh_oauth_signin_btn')), findsOneWidget);
    },
  );

  testWidgets(
    'unconfigured OAuth status shows explanation, no sign-in button, public import stays enabled',
    (tester) async {
      final requests = <http.Request>[];
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: _publicRepoClient(requests),
      );
      expect(controller.isGitHubConnected, isFalse);

      await openImportDialog(tester, controller);

      expect(controller.gitHubOAuthStatus?.configured, isFalse);
      expect(
        find.byKey(const ValueKey('github_source_signin_unavailable')),
        findsOneWidget,
      );
      expect(find.text(_signInUnavailableEn), findsOneWidget);
      // The dead-end sign-in button must not be offered in this build.
      expect(find.byKey(const ValueKey('gh_oauth_signin_btn')), findsNothing);
      // No raw developer build instruction anywhere in the dialog.
      expect(find.textContaining('GITHUB_OAUTH_CLIENT_ID'), findsNothing);
      expect(find.textContaining('configured local build'), findsNothing);
      expect(find.textContaining('Exception:'), findsNothing);

      // Public import remains first-class: repo input and submit are enabled.
      final repoInput = tester.widget<TextField>(
        find.byKey(const ValueKey('github_import_repo_input')),
      );
      expect(repoInput.enabled, isTrue);
      final submit = tester.widget<FilledButton>(
        find.byKey(const ValueKey('github_import_submit_btn')),
      );
      expect(submit.onPressed, isNotNull);
    },
  );

  testWidgets('configured OAuth status still offers the sign-in button', (
    tester,
  ) async {
    final controller = await createController(
      oauthConfigured: true,
      gitHubClient: MockClient((_) async => http.Response('{}', 404)),
    );

    await openImportDialog(tester, controller);

    expect(controller.gitHubOAuthStatus?.configured, isTrue);
    expect(
      find.byKey(const ValueKey('github_source_signin_unavailable')),
      findsNothing,
    );
    final button = tester.widget<OutlinedButton>(
      find.byKey(const ValueKey('gh_oauth_signin_btn')),
    );
    expect(button.onPressed, isNotNull);
    // Hint must not claim sign-in is required for public repositories.
    expect(
      find.textContaining('Public repositories need no sign-in'),
      findsOneWidget,
    );
  });

  testWidgets(
    'public repo imports without sign-in or token via mocked GitHub API',
    (tester) async {
      final requests = <http.Request>[];
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: _publicRepoClient(requests),
      );
      expect(controller.isGitHubConnected, isFalse);
      expect(controller.hasGitHubToken, isFalse);

      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();

      // Dialog closed with a successful import.
      expect(
        find.byKey(const ValueKey('custom_theme_import_dialog')),
        findsNothing,
      );
      expect(controller.selectedTheme.id, 'public-theme');
      expect(controller.selectedTheme.name, 'Public Theme');

      // Repo meta + tree + blobs were fetched, none carrying an auth header.
      final paths = requests.map((r) => r.url.path).toList();
      expect(paths, contains('/repos/public-owner/public-theme'));
      expect(
        paths,
        contains('/repos/public-owner/public-theme/git/trees/main'),
      );
      expect(paths.where((p) => p.contains('/git/blobs/')), hasLength(3));
      expect(
        requests.every((r) => r.headers['authorization'] == null),
        isTrue,
        reason: 'public import must not require or send a token',
      );
    },
  );

  testWidgets(
    'nonstarter full-site import requires confirmation and uses the exact ref',
    (tester) async {
      final requests = <http.Request>[];
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: _publicRepoClient(requests, withSample: true),
      );
      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      await tester.enterText(
        find.byKey(const ValueKey('github_import_branch_input')),
        'exact-ref',
      );
      final optIn = find.byKey(
        const ValueKey('github_import_full_site_checkbox'),
      );
      expect(tester.widget<CheckboxListTile>(optIn).value, isFalse);
      await tester.ensureVisible(optIn);
      await tester.tap(optIn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Import the full repository site?'), findsOneWidget);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(controller.content!.site.name, 'Import Studio');
      expect(
        requests.where((r) => r.url.path.contains('/git/trees/')),
        isEmpty,
      );
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Import Theme + Demo Content'));
      await tester.pumpAndSettle();
      expect(controller.content!.site.name, 'Synthetic repository');
      expect(controller.content!.pages.single.title, 'About fixture');
      expect(
        controller.selectedTheme.bundleUrl,
        'github://public-owner/public-theme@exact-ref',
      );
      expect(
        requests
            .where((r) => r.url.path.contains('/git/trees/'))
            .map((r) => r.url.path),
        ['/repos/public-owner/public-theme/git/trees/exact-ref'],
      );
      expect(
        (await controller.store.readOfflineContent())!.site.name,
        'Synthetic repository',
      );
    },
  );

  testWidgets(
    'private repository DNS failure after sign-in can retry at narrow large text',
    (tester) async {
      const token = 'ghu_synthetic-fixture-not-a-secret';
      const raw = 'Failed host lookup: api.github.com synthetic-secret';
      final requests = <http.Request>[];
      var failed = false;
      final controller = await createController(
        oauthConfigured: true,
        gitHubClient: _publicRepoClient(
          requests,
          privateFixture: true,
          intercept: (request) async {
            switch (request.url.path) {
              case '/user':
                return http.Response('{"login":"public-owner"}', 200);
              case '/user/installations':
                return http.Response('{"installations":[{"id":1}]}', 200);
              case '/user/installations/1/repositories':
                return http.Response(
                  '{"repositories":[{"full_name":"public-owner/public-theme","name":"public-theme","private":true,"default_branch":"main"}]}',
                  200,
                );
              case '/repos/public-owner/public-theme':
                if (!failed) {
                  failed = true;
                  throw http.ClientException(raw, request.url);
                }
            }
            return null;
          },
        ),
      );
      await controller.connectGitHub(token: token);
      expect(controller.isGitHubConnected, isTrue);
      await openImportDialog(tester, controller);
      final input = find.byKey(const ValueKey('github_import_repo_input'));
      await tester.enterText(input, 'public-owner/public-theme');
      tester.view.physicalSize = const Size(320, 640);
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpAndSettle();
      final submit = find.byKey(const ValueKey('github_import_submit_btn'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final errorText = find.text(
        controller.l10n.t('github.repositoryDnsError'),
      );
      expect(errorText, findsOneWidget);
      await tester.ensureVisible(errorText);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('synthetic-secret'), findsNothing);
      expect(find.textContaining('ClientException'), findsNothing);
      expect(find.textContaining('https://api.github.com'), findsNothing);
      expect(find.textContaining(token), findsNothing);
      expect(controller.selectedTheme.id, 'asan-starter');
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(
        requests.where((r) => r.url.path == '/repos/public-owner/public-theme'),
        hasLength(1),
        reason: 'no hidden automated replay',
      );
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('custom_theme_import_dialog')),
        findsNothing,
      );
      expect(controller.selectedTheme.id, 'public-theme');
      expect(controller.isGitHubConnected, isTrue);
      final importRequests = requests.where(
        (r) => r.url.path.startsWith('/repos/'),
      );
      expect(importRequests, isNotEmpty);
      expect(
        importRequests.every(
          (r) =>
              r.url.scheme == 'https' &&
              r.url.host == 'api.github.com' &&
              r.headers['authorization'] == 'Bearer $token',
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'repository timeout aborts and discards late response after cancel',
    (tester) async {
      final requests = <http.BaseRequest>[];
      final response = Completer<http.StreamedResponse>();
      var aborted = false;
      var lateBodyCanceled = false;
      final lateBody = StreamController<List<int>>(
        onCancel: () => lateBodyCanceled = true,
      );
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: MockClient.streaming((request, requestBody) async {
          requests.add(request);
          expect(request, isA<http.Abortable>());
          unawaited(
            (request as http.Abortable).abortTrigger!.then(
              (_) => aborted = true,
            ),
          );
          await requestBody.drain<void>();
          // Simulate an injected client that acknowledges the trigger but
          // does not stop its pending send.
          return response.future;
        }),
      );
      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      final submit = find.byKey(const ValueKey('github_import_submit_btn'));
      await tester.tap(submit);
      await tester.pump();
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      await tester.pump(const Duration(minutes: 2, seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.text(controller.l10n.t('github.repositoryTimeoutError')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(requests, hasLength(1));
      expect(aborted, isTrue);
      await tester.tap(find.text('Cancel').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('custom_theme_import_dialog')),
        findsNothing,
      );
      // A late response is neither read nor allowed to resume the import.
      response.complete(http.StreamedResponse(lateBody.stream, 200));
      lateBody.add(utf8.encode('{"default_branch":"main"}'));
      await tester.pumpAndSettle();
      expect(lateBodyCanceled, isTrue);
      unawaited(lateBody.close());
      expect(controller.selectedTheme.id, 'asan-starter');
      expect(controller.content!.site.name, 'Import Studio');
      expect(requests, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stalled repository body cancels before explicit successful retry',
    (tester) async {
      var activeStalledBodies = 0;
      var aborted = false;
      var calls = 0;
      final body = StreamController<List<int>>(
        onListen: () => activeStalledBodies++,
        onCancel: () => activeStalledBodies--,
      );
      final requests = <http.Request>[];
      final fallback = _publicRepoClient(requests);
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: MockClient.streaming((request, requestBody) async {
          calls++;
          await requestBody.drain<void>();
          if (calls == 1) {
            expect(request, isA<http.Abortable>());
            unawaited(
              (request as http.Abortable).abortTrigger!.then(
                (_) => aborted = true,
              ),
            );
            return http.StreamedResponse(body.stream, 200);
          }
          expect(
            activeStalledBodies,
            0,
            reason: 'no prior active reader at retry',
          );
          final followup = http.Request(request.method, request.url)
            ..headers.addAll(request.headers);
          return fallback.send(followup);
        }),
      );
      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      final submit = find.byKey(const ValueKey('github_import_submit_btn'));
      await tester.tap(submit);
      await tester.pump();
      body.add(utf8.encode('{"default_branch":'));
      await tester.pump();
      expect(activeStalledBodies, 1);
      await tester.pump(const Duration(minutes: 2, seconds: 1));
      await tester.pumpAndSettle();
      expect(
        find.text(controller.l10n.t('github.repositoryTimeoutError')),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
      expect(calls, 1);
      expect(aborted, isTrue);
      expect(activeStalledBodies, 0);
      expect(controller.selectedTheme.id, 'asan-starter');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('custom_theme_import_dialog')),
        findsNothing,
      );
      expect(controller.selectedTheme.id, 'public-theme');
      expect(calls, 6); // failed metadata + successful metadata/tree/3 blobs
      body.add(utf8.encode('"main"}'));
      unawaited(body.close());
      await tester.pumpAndSettle();
      expect(activeStalledBodies, 0);
      expect(controller.selectedTheme.id, 'public-theme');
      expect(tester.takeException(), isNull);
    },
  );

  for (final (description, delayedHeaders, stalledRedirectBody) in [
    ('abort follows trusted redirect with no bearer', false, false),
    ('late redirect headers never initiate the target request', true, false),
    ('abort cancels stalled redirect body and never follows', false, true),
  ]) {
    testWidgets(description, (tester) async {
      final requests = <http.BaseRequest>[];
      final triggers = <Future<void>>[];
      var canceled = false;
      var abortCount = 0;
      final stalled = StreamController<List<int>>(
        onCancel: () => canceled = true,
      );
      final late = Completer<http.StreamedResponse>();
      final publisher = GitHubPagesPublisher(
        secretStore: _MemorySecretStore(),
        httpClient: MockClient.streaming((request, requestBody) async {
          requests.add(request);
          if (request is! http.Abortable) {
            throw StateError('Abort signal lost on guarded redirect');
          }
          final trigger = request.abortTrigger!;
          triggers.add(trigger);
          unawaited(trigger.then((_) => abortCount++));
          await requestBody.drain<void>();
          if (request.url.host == 'api.github.com') {
            final redirect = http.StreamedResponse(
              delayedHeaders || stalledRedirectBody
                  ? stalled.stream
                  : const Stream<List<int>>.empty(),
              302,
              headers: {
                'location': 'https://objects.githubusercontent.com/fixture',
              },
            );
            if (delayedHeaders) return late.future;
            return redirect;
          }
          return http.StreamedResponse(stalled.stream, 200);
        }),
      );
      final pending = publisher.fetchRepoThemeFiles(
        repoFullName: 'public-owner/public-theme',
        accessToken: 'synthetic-fixture-not-a-secret',
      );
      Object? failure;
      var succeeded = false;
      final observed = pending.then<void>(
        (_) => succeeded = true,
        onError: (Object error, StackTrace _) => failure = error,
      );
      await tester.pump();
      final expectedCalls = delayedHeaders || stalledRedirectBody ? 1 : 2;
      expect(requests, hasLength(expectedCalls));
      expect(
        requests.first.headers['authorization'],
        'Bearer synthetic-fixture-not-a-secret',
      );
      if (expectedCalls == 2) {
        expect(requests.last.url.host, 'objects.githubusercontent.com');
        expect(requests.last.headers['authorization'], isNull);
        expect(identical(triggers.first, triggers.last), isTrue);
      }
      await tester.pump(const Duration(minutes: 2, seconds: 1));
      await observed;
      expect(succeeded, isFalse);
      expect(
        failure,
        isA<GitHubRequestException>().having(
          (error) => error.failure,
          'failure',
          GitHubRequestFailure.timeout,
        ),
      );
      await tester.pumpAndSettle();
      if (delayedHeaders) {
        late.complete(
          http.StreamedResponse(
            stalled.stream,
            302,
            headers: {
              'location': 'https://objects.githubusercontent.com/fixture',
            },
          ),
        );
        await tester.pumpAndSettle();
      }
      expect(abortCount, expectedCalls);
      expect(canceled, isTrue);
      expect(requests, hasLength(expectedCalls));
      unawaited(stalled.close());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  for (final providerBody in ['synthetic-secret', '{"default_branch":true}']) {
    testWidgets('invalid repository response hides decoder details', (
      tester,
    ) async {
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: MockClient((_) async => http.Response(providerBody, 200)),
      );
      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text(controller.l10n.t('github.repositoryInvalidResponse')),
        findsOneWidget,
      );
      expect(find.textContaining('synthetic-secret'), findsNothing);
      expect(find.textContaining('FormatException'), findsNothing);
      expect(find.textContaining('subtype of type'), findsNothing);
      expect(controller.selectedTheme.id, 'asan-starter');
    });
  }

  for (final (status, headers, expectedKey) in [
    (
      403,
      <String, String>{'x-ratelimit-remaining': '0'},
      'github.repositoryRateLimitError',
    ),
    (429, <String, String>{}, 'github.repositoryRateLimitError'),
    (503, <String, String>{}, 'github.repositoryHttpError'),
  ]) {
    testWidgets('repository HTTP $status hides provider payload', (
      tester,
    ) async {
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: MockClient(
          (_) async => http.Response(
            '{"message":"External synthetic-secret and GITHUB_OAUTH_CLIENT_ID"}',
            status,
            headers: headers,
          ),
        ),
      );
      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'public-owner/public-theme',
      );
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();
      expect(
        find.text(controller.l10n.tf(expectedKey, {'status': status})),
        findsOneWidget,
      );
      expect(find.textContaining('synthetic-secret'), findsNothing);
      expect(find.textContaining('GITHUB_OAUTH_CLIENT_ID'), findsNothing);
      expect(controller.selectedTheme.id, 'asan-starter');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'private repo without access shows localized actionable error, not raw API dump',
    (tester) async {
      final requests = <http.Request>[];
      final controller = await createController(
        oauthConfigured: false,
        gitHubClient: MockClient((request) async {
          requests.add(request);
          return http.Response(
            jsonEncode({'message': 'Not Found'}),
            404,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await openImportDialog(tester, controller);
      await tester.enterText(
        find.byKey(const ValueKey('github_import_repo_input')),
        'someone/private-theme',
      );
      await tester.tap(find.byKey(const ValueKey('github_import_submit_btn')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('custom_theme_import_dialog')),
        findsOneWidget,
      );
      expect(find.text(_privateRepoAccessEn), findsOneWidget);
      expect(find.textContaining('Exception:'), findsNothing);
      expect(find.textContaining('404'), findsNothing);
      expect(find.textContaining('Not Found'), findsNothing);
      expect(find.textContaining('GITHUB_OAUTH_CLIENT_ID'), findsNothing);
    },
  );
}
