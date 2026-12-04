import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:asan_studio/services/offline_media_service.dart';
import 'package:asan_studio/services/offline_store.dart';
import 'package:asan_studio/state/studio_controller.dart';
import 'package:asan_studio/core/interfaces/studio_interfaces.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/state/publishing_controller.dart';

class _FakePublishingApi implements PublishingApiGateway {
  CloudflareStatus statusResponse = const CloudflareStatus(
    authenticated: false,
    connectionState: 'disconnected',
  );
  List<CloudflareProject> projectsResponse = const [];
  bool connectLeavesUnauthenticated = false;
  bool pendingAuth = false;
  bool throwOnPublish = false;
  Set<String> takenGlobalProjectNames = {};
  bool failAfterCreatingProject = false;
  int createProjectCalls = 0;

  @override
  bool get cloudflareOAuthConfigured => true;

  @override
  Stream<String> get cloudflareIncomingCallbacks => const Stream.empty();

  @override
  Future<bool> hasPendingCloudflareAuth() async => pendingAuth;

  @override
  Future<CloudflareStatus> getCloudflareStatus() async => statusResponse;

  @override
  Future<List<CloudflareProject>> getCloudflareProjects() async =>
      projectsResponse;

  @override
  Future<CloudflareProject?> findCloudflareProject(String projectName) async =>
      projectsResponse.where((p) => p.name == projectName).firstOrNull;

  @override
  Future<void> connectCloudflare() async {
    if (!connectLeavesUnauthenticated) {
      pendingAuth = false;
      statusResponse = CloudflareStatus(
        authenticated: true,
        accounts: [CloudflareAccount(id: 'a' * 32, name: 'Demo')],
        accountId: 'a' * 32,
        accountName: 'Demo',
        authMode: 'oauth',
        connectionState: 'connected',
      );
    }
  }

  @override
  Future<void> connectCloudflareWithToken(String token) async {
    if (!connectLeavesUnauthenticated) {
      pendingAuth = false;
      statusResponse = CloudflareStatus(
        authenticated: true,
        accounts: [CloudflareAccount(id: 'a' * 32, name: 'Demo Token')],
        accountId: 'a' * 32,
        accountName: 'Demo Token',
        authMode: 'api_token',
        connectionState: 'connected',
      );
    }
  }

  @override
  Future<void> completeCloudflareCallback(String callbackUrl) async {
    pendingAuth = false;
    statusResponse = CloudflareStatus(
      authenticated: true,
      accounts: [CloudflareAccount(id: 'a' * 32, name: 'Demo')],
      accountId: 'a' * 32,
      accountName: 'Demo',
      connectionState: 'connected',
    );
  }

  @override
  Future<void> cancelPendingCloudflareAuth() async {
    pendingAuth = false;
  }

  @override
  void setCloudflareBuildFiles(Map<String, Uint8List> files) {}

  @override
  Future<void> disconnectCloudflare() async {
    statusResponse = const CloudflareStatus(
      authenticated: false,
      connectionState: 'disconnected',
    );
    projectsResponse = const [];
  }

  @override
  Future<void> selectCloudflareAccount(String accountId) async {
    statusResponse = CloudflareStatus(
      authenticated: true,
      accounts: statusResponse.accounts,
      accountId: accountId,
      connectionState: 'connected',
    );
  }

  @override
  Future<void> selectCloudflareProject(String projectName) async {
    statusResponse = CloudflareStatus(
      authenticated: true,
      accounts: statusResponse.accounts,
      accountId: statusResponse.accountId,
      projectName: projectName,
      connectionState: 'connected',
    );
  }

  @override
  Future<CloudflareProject> createCloudflareProject(String projectName) async {
    createProjectCalls++;
    if (takenGlobalProjectNames.contains(projectName)) {
      throw const ApiException(
        'A project with this name already exists.',
        statusCode: 409,
      );
    }
    final created = CloudflareProject(
      name: projectName,
      productionBranch: 'main',
    );
    projectsResponse = [...projectsResponse, created];
    if (failAfterCreatingProject) {
      throw const ApiException('Cloudflare internal error', statusCode: 500);
    }
    statusResponse = CloudflareStatus(
      authenticated: true,
      accounts: statusResponse.accounts,
      accountId: statusResponse.accountId,
      projectName: projectName,
      projectProductionBranch: 'main',
      connectionState: 'connected',
    );
    return created;
  }

  @override
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  }) async {
    if (throwOnPublish) {
      throw const ApiException('بارگذاری ناموفق بود.');
    }
    return CloudflarePublishResult(
      url: 'https://studio-preview.my-site.pages.dev/',
      verified: true,
      environment: environment,
      projectName: statusResponse.projectName,
    );
  }
}

class _ProductionApi extends StudioApiClient {
  final calls = <String>[];
  String? projectName;

  @override
  Future<CloudflareStatus> getCloudflareStatus() async => CloudflareStatus(
    authenticated: true,
    accountId: 'test-account',
    projectName: projectName,
  );

  @override
  Future<List<CloudflareProject>> getCloudflareProjects() async => [];

  @override
  Future<CloudflareProject?> findCloudflareProject(String name) async =>
      name == projectName
          ? CloudflareProject(name: name, productionBranch: 'main')
          : null;

  @override
  Future<CloudflareProject> createCloudflareProject(String name) async {
    calls.add('create:$name');
    projectName = name;
    return CloudflareProject(name: name, productionBranch: 'main');
  }

  @override
  void setCloudflareBuildFiles(Map<String, Uint8List> files) {
    if (files.isEmpty) return;
    expect(files, contains('index.html'));
    calls.add('build');
  }

  @override
  Future<CloudflarePublishResult> publishCloudflare(
    String environment, {
    void Function(String message)? onProgress,
  }) async {
    calls.add('publish:$environment');
    return CloudflarePublishResult(
      url: 'https://my-portfolio.pages.dev',
      environment: environment,
      verified: true,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Production publish builds and creates a destination once', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final api = _ProductionApi();
    final controller = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: api,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'My Portfolio');
    await controller.loadCloudflareState();

    expect(controller.canPublishCloudflareProduction, isTrue);
    await controller.publishCloudflare('production');
    await controller.publishCloudflare('production');

    expect(api.calls, [
      'build',
      'create:my-portfolio',
      'publish:production',
      'build',
      'publish:production',
    ]);
  });

  test('Dirty edits are saved locally before production publish without server sync', () async {
    SharedPreferences.setMockInitialValues({});
    final store = OfflineStore();
    final api = _ProductionApi();
    final controller = StudioController(
      store: store,
      mediaService: OfflineMediaService(store),
      api: api,
    );
    addTearDown(controller.dispose);
    await controller.init();
    await controller.initializeSite('new-site', siteName: 'Offline Studio');
    controller.createPage(title: 'About', slug: 'about');
    expect(controller.dirty, isTrue);

    await controller.loadCloudflareState();
    await controller.publishCloudflare('production');

    expect(controller.dirty, isFalse);
    expect(api.calls, ['build', 'create:offline-studio', 'publish:production']);
  });

  test(
    'Production publish selects the matching site over an old selection',
    () async {
      final api = _FakePublishingApi()
        ..statusResponse = const CloudflareStatus(
          authenticated: true,
          accountId: 'test-account',
          projectName: 'other-site',
        )
        ..projectsResponse = [
          const CloudflareProject(name: 'my-portfolio', productionBranch: 'main'),
        ];
      final controller = PublishingController(api: api);
      await controller.loadCloudflareState();
      await controller.useCloudflareProject('my-portfolio');

      expect(controller.cloudflareStatus?.projectName, 'my-portfolio');
    },
  );

  test('all four hosts are supported and unsupported ids are rejected', () {
    final controller = PublishingController(api: _FakePublishingApi());
    expect(controller.selectedProviderId, 'cloudflare-pages');
    for (final id in [
      'cloudflare-pages',
      'github-pages',
      'arvan-cloud',
      'ftp',
    ]) {
      expect(
        controller.providers.firstWhere((p) => p.id == id).supported,
        isTrue,
      );
      expect(controller.selectProvider(id), isTrue);
      expect(controller.selectedProviderId, id);
    }
    expect(controller.selectProvider('unknown-host'), isFalse);
    expect(controller.selectedProviderId, 'ftp');
  });

  test(
    'connectCloudflare fails when status does not verify authentication',
    () async {
      final api = _FakePublishingApi()..connectLeavesUnauthenticated = true;
      final controller = PublishingController(api: api);

      await expectLater(
        controller.connectCloudflare(),
        throwsA(isA<ApiException>()),
      );
      expect(controller.isCloudflareConnected, isFalse);
      expect(controller.lastFailedAction, 'connect');
    },
  );

  test(
    'canPublish stays false until connection, project, and build are ready',
    () async {
      final api = _FakePublishingApi();
      final controller = PublishingController(api: api);

      expect(
        controller.canPublish(
          previewAvailable: true,
          busy: false,
          dirty: false,
        ),
        isFalse,
      );

      await controller.connectCloudflare();
      expect(
        controller.canPublish(
          previewAvailable: true,
          busy: false,
          dirty: false,
        ),
        isFalse,
      );

      await controller.createCloudflareProject('my-site');
      expect(
        controller.canPublish(
          previewAvailable: false,
          busy: false,
          dirty: false,
        ),
        isFalse,
      );
      expect(
        controller.canPublish(previewAvailable: true, busy: false, dirty: true),
        isFalse,
      );
      expect(
        controller.canPublish(
          previewAvailable: true,
          busy: false,
          dirty: false,
        ),
        isFalse,
      );
      controller.setCloudflareBuildFiles({
        'index.html': Uint8List.fromList([1]),
      });
      expect(
        controller.canPublish(
          previewAvailable: true,
          busy: false,
          dirty: false,
        ),
        isTrue,
      );
    },
  );

  test('first publish recovers a project created despite a server error', () async {
    final api = _FakePublishingApi()..failAfterCreatingProject = true;
    await api.connectCloudflare();
    final controller = PublishingController(api: api);
    await controller.loadCloudflareState();

    await controller.useCloudflareProject('my-portfolio');
    final result = await controller.publishCloudflare('production');

    expect(api.createProjectCalls, 1);
    expect(controller.cloudflareStatus?.projectName, 'my-portfolio');
    expect(result.verified, isTrue);
  });

  test('invalid project slug is rejected without calling API', () async {
    final controller = PublishingController(api: _FakePublishingApi());
    await expectLater(
      controller.createCloudflareProject('Invalid_Name'),
      throwsA(isA<ApiException>()),
    );
    expect(controller.lastFailedAction, 'create_project');
  });

  test(
    'useCloudflareProject falls back to scoped project name when global subdomain is taken',
    () async {
      final api = _FakePublishingApi()
        ..takenGlobalProjectNames = {'my-portfolio'}
        ..statusResponse = CloudflareStatus(
          authenticated: true,
          accounts: [CloudflareAccount(id: 'a' * 32, name: 'Demo')],
          accountId: 'a' * 32,
        );
      final controller = PublishingController(api: api);
      await controller.loadCloudflareState();
      await controller.useCloudflareProject('my-portfolio');

      expect(controller.cloudflareStatus?.projectName, startsWith('my-portfolio-'));
      expect(
        PublishingController.isValidProjectName(
          controller.cloudflareStatus!.projectName!,
        ),
        isTrue,
      );
    },
  );

  test(
    'connectCloudflareWithToken connects using api_token auth mode and custom project name is created on first publish',
    () async {
      SharedPreferences.setMockInitialValues({});
      final api = _FakePublishingApi();
      final controller = PublishingController(api: api);

      await controller.connectCloudflareWithToken('token-value');
      expect(controller.isCloudflareConnected, isTrue);
      expect(controller.cloudflareStatus?.authMode, 'api_token');

      final targetSlug = PublishingController.normalizeCloudflareProjectName(
        'Custom Studio Site',
      );
      await controller.useCloudflareProject(targetSlug);
      expect(controller.cloudflareStatus?.projectName, 'custom-studio-site');

      controller.setCloudflareBuildFiles({
        'index.html': Uint8List.fromList([1, 2, 3]),
      });
      final result = await controller.publishCloudflare('production');
      expect(result.url, 'https://studio-preview.my-site.pages.dev/');
      expect(
        controller.publishedUrlFor('cloudflare-pages'),
        'https://studio-preview.my-site.pages.dev/',
      );
    },
  );

  test(
    'StudioController persists published URLs per host and forwards custom projectName',
    () async {
      SharedPreferences.setMockInitialValues({});
      final store = OfflineStore();
      final api = _ProductionApi();
      final controller = StudioController(
        store: store,
        mediaService: OfflineMediaService(store),
        api: api,
      );
      addTearDown(controller.dispose);
      await controller.init();
      await controller.initializeSite('new-site', siteName: 'Ignored Name');
      await controller.loadCloudflareState();

      expect(controller.publishedUrlForProvider('cloudflare-pages'), isNull);
      await controller.publishCloudflare(
        'production',
        projectName: 'Custom Target',
      );

      expect(api.calls, [
        'build',
        'create:custom-target',
        'publish:production',
      ]);
      expect(
        controller.publishedUrlForProvider('cloudflare-pages'),
        'https://my-portfolio.pages.dev',
      );

      final reloaded = PublishingController(api: _FakePublishingApi());
      await reloaded.loadAllHostStates();
      expect(
        reloaded.publishedUrlFor('cloudflare-pages'),
        'https://my-portfolio.pages.dev',
      );
    },
  );
}
