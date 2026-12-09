import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/studio_theme.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/ftp_publisher.dart';
import '../services/github_pages_publisher.dart';
import '../state/publishing_controller.dart';
import '../state/studio_controller.dart';
import '../widgets/account_signin_dialog.dart';
import '../widgets/studio_ui.dart';

class PublishScreen extends StatefulWidget {
  final StudioController controller;

  const PublishScreen({super.key, required this.controller});

  @override
  State<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends State<PublishScreen>
    with WidgetsBindingObserver {
  final TextEditingController _callbackController = TextEditingController();

  // Cloudflare Pages fields
  final TextEditingController _cfTokenController = TextEditingController();
  final TextEditingController _cfProjectController = TextEditingController();
  bool _cfUseTokenAuth = false;
  bool _cfShowOptions = false;
  bool _cfAuthChoiceInitialized = false;
  bool _cfObscureToken = true;
  bool _cfHydrated = false;
  StreamSubscription<String>? _cfCallbackSub;

  // GitHub Pages fields
  final TextEditingController _ghUserController = TextEditingController();
  final TextEditingController _ghTokenController = TextEditingController();
  final TextEditingController _ghRepoController = TextEditingController();
  final TextEditingController _ghRepoFilterController = TextEditingController();
  final TextEditingController _ghBranchController = TextEditingController(
    text: 'gh-pages',
  );
  String _ghAuthMode = 'oauth'; // 'oauth' | 'token' | 'username'
  bool _ghAuthModeInitialized = false;
  bool _ghObscureToken = true;
  bool _ghLoadingRepos = false;
  String? _ghRepoLoadError;
  List<GitHubRepoSummary> _ghRepos = const [];
  bool _ghShowOptions = false;
  bool _ghHydrated = false;

  // ArvanCloud fields
  final TextEditingController _arvanAccessController = TextEditingController();
  final TextEditingController _arvanSecretController = TextEditingController();
  final TextEditingController _arvanBucketController = TextEditingController();
  final TextEditingController _arvanEndpointController =
      TextEditingController();
  String _arvanRegion = ArvanCloudPublisher.presets.first.region;
  bool _arvanCustomRegion = false;
  bool _arvanHydrated = false;

  // FTP fields
  final TextEditingController _ftpHostController = TextEditingController();
  final TextEditingController _ftpPortController = TextEditingController(
    text: '21',
  );
  final TextEditingController _ftpUserController = TextEditingController();
  final TextEditingController _ftpPassController = TextEditingController();
  final TextEditingController _ftpPathController = TextEditingController(
    text: '/public_html',
  );
  final TextEditingController _ftpUrlController = TextEditingController();
  bool _ftpUseFtps = false;
  bool _ftpHydrated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cfCallbackSub = widget.controller.cloudflareIncomingCallbacks.listen((url) {
      if (!mounted) return;
      final c = widget.controller;
      if (!c.busy && c.cloudflareStatus?.authenticated != true) {
        c.completeCloudflareCallback(url);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _loadInitialStates();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final c = widget.controller;
      if (!c.busy &&
          c.cloudflareStatus?.authenticated != true &&
          c.hasPendingCloudflareAuth) {
        c.loadCloudflareState();
      }
    }
  }

  Future<void> _loadInitialStates() async {
    await widget.controller.loadPublishStates();
    if (!mounted) return;
    _hydrateHostFields();
    if (widget.controller.isGitHubConnected) {
      unawaited(_loadGitHubRepos());
    }
  }

  void _hydrateHostFields() {
    final c = widget.controller;
    final defaultSlug = c.derivedCloudflareProjectName;

    if (!_cfAuthChoiceInitialized) {
      _cfUseTokenAuth = !c.cloudflareOAuthConfigured;
      _cfAuthChoiceInitialized = true;
    }

    if (!_ghAuthModeInitialized && c.gitHubStatus != null) {
      _ghAuthMode = c.gitHubOAuthConfigured ? 'oauth' : 'token';
      _ghAuthModeInitialized = true;
    }

    if (!_cfHydrated) {
      final cf = c.cloudflareStatus;
      if ((cf?.projectName ?? '').isNotEmpty) {
        _cfProjectController.text = cf!.projectName!;
        _cfHydrated = true;
      } else if (defaultSlug.isNotEmpty && _cfProjectController.text.isEmpty) {
        _cfProjectController.text = defaultSlug;
        if (cf != null) _cfHydrated = true;
      }
    }

    if (!_ghHydrated) {
      final gh = c.gitHubStatus;
      if (gh != null) {
        if ((gh.username ?? '').isNotEmpty && _ghUserController.text.isEmpty) {
          _ghUserController.text = gh.username!;
        }
        if ((gh.repoName ?? '').isNotEmpty) {
          _ghRepoController.text = gh.repoName!;
        } else if (defaultSlug.isNotEmpty) {
          _ghRepoController.text = defaultSlug;
        }
        _ghBranchController.text = gh.branch;
        _ghHydrated = true;
      } else if (defaultSlug.isNotEmpty && _ghRepoController.text.isEmpty) {
        _ghRepoController.text = defaultSlug;
      }
    }

    if (!_arvanHydrated) {
      final ar = c.arvanStatus;
      if (ar != null) {
        if ((ar.bucketName ?? '').isNotEmpty) {
          _arvanBucketController.text = ar.bucketName!;
        } else if (defaultSlug.isNotEmpty) {
          _arvanBucketController.text = ArvanCloudPublisher.normalizeBucketName(
            defaultSlug,
          );
        }
        final matchesPreset = ArvanCloudPublisher.presets.any(
          (p) => p.region == ar.region,
        );
        if (matchesPreset) {
          _arvanRegion = ar.region;
          _arvanCustomRegion = false;
        } else {
          _arvanCustomRegion = true;
          _arvanRegion = ar.region;
          _arvanEndpointController.text = ar.endpoint;
        }
        _arvanHydrated = true;
      } else if (defaultSlug.isNotEmpty && _arvanBucketController.text.isEmpty) {
        _arvanBucketController.text = ArvanCloudPublisher.normalizeBucketName(
          defaultSlug,
        );
      }
    }

    if (!_ftpHydrated) {
      final ftp = c.ftpStatus;
      if (ftp != null) {
        if (ftp.host.isNotEmpty) _ftpHostController.text = ftp.host;
        _ftpPortController.text = ftp.port.toString();
        if (ftp.username.isNotEmpty) _ftpUserController.text = ftp.username;
        if (ftp.remotePath.isNotEmpty) {
          _ftpPathController.text = ftp.remotePath;
        }
        _ftpUseFtps = ftp.useFtps;
        if (ftp.publicUrl != null && ftp.publicUrl!.isNotEmpty) {
          _ftpUrlController.text = ftp.publicUrl!;
        }
        _ftpHydrated = true;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cfCallbackSub?.cancel();
    _callbackController.dispose();
    _cfTokenController.dispose();
    _cfProjectController.dispose();
    _ghUserController.dispose();
    _ghTokenController.dispose();
    _ghRepoController.dispose();
    _ghRepoFilterController.dispose();
    _ghBranchController.dispose();
    _arvanAccessController.dispose();
    _arvanSecretController.dispose();
    _arvanBucketController.dispose();
    _arvanEndpointController.dispose();
    _ftpHostController.dispose();
    _ftpPortController.dispose();
    _ftpUserController.dispose();
    _ftpPassController.dispose();
    _ftpPathController.dispose();
    _ftpUrlController.dispose();
    super.dispose();
  }

  Uri? _parseHttpUri(String? raw) {
    final uri = Uri.tryParse(raw ?? '');
    if (uri != null &&
        (uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.host.isNotEmpty) {
      return uri;
    }
    return null;
  }

  Future<void> _submitCallback(StudioLocalizations l10n) async {
    final value = _callbackController.text.trim();
    if (value.isEmpty) {
      widget.controller.showMessage(
        l10n.t('publish.cfCallbackRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.completeCloudflareCallback(value);
    if (mounted && widget.controller.cloudflareStatus?.authenticated == true) {
      _callbackController.clear();
    }
  }

  Future<void> _submitCloudflareTokenConnect(StudioLocalizations l10n) async {
    final token = _cfTokenController.text.trim();
    if (token.isEmpty) {
      widget.controller.showMessage(
        l10n.t('publish.cfTokenRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.connectCloudflareWithToken(token);
    if (mounted && widget.controller.cloudflareStatus?.authenticated == true) {
      _cfTokenController.clear();
    }
  }

  Future<void> _loadGitHubRepos() async {
    if (!widget.controller.isGitHubConnected || _ghLoadingRepos) return;
    setState(() {
      _ghLoadingRepos = true;
      _ghRepoLoadError = null;
    });
    try {
      final repos = await widget.controller.listGitHubRepositories();
      if (!mounted) return;
      setState(() {
        _ghRepos = repos;
        _ghLoadingRepos = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _ghRepoLoadError = e.toString();
        _ghLoadingRepos = false;
      });
    }
  }

  Future<void> _submitGitHubOAuthConnect(StudioLocalizations l10n) async {
    await widget.controller.connectGitHubWithOAuth(
      repoName: _ghRepoController.text.trim(),
      branch: _ghBranchController.text.trim(),
    );
    if (mounted && widget.controller.isGitHubConnected) {
      final status = widget.controller.gitHubStatus;
      if (status?.repoName != null && status!.repoName!.isNotEmpty) {
        _ghRepoController.text = status.repoName!;
      }
      unawaited(_loadGitHubRepos());
    }
  }

  Future<void> _submitGitHubTokenConnect(StudioLocalizations l10n) async {
    final token = _ghTokenController.text.trim();
    if (token.isEmpty) {
      widget.controller.showMessage(
        l10n.t('publish.ghTokenRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.connectGitHub(
      token: token,
      repoName: _ghRepoController.text.trim(),
      branch: _ghBranchController.text.trim(),
    );
    if (mounted && widget.controller.isGitHubConnected) {
      _ghTokenController.clear();
      final status = widget.controller.gitHubStatus;
      if (status?.repoName != null && status!.repoName!.isNotEmpty) {
        _ghRepoController.text = status.repoName!;
      }
      unawaited(_loadGitHubRepos());
    }
  }

  Future<void> _submitGitHubConnect(StudioLocalizations l10n) async {
    final username = _ghUserController.text.trim();
    if (username.isEmpty) {
      widget.controller.showMessage(
        l10n.t('publish.ghUsernameRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.connectGitHubByUsername(
      username: username,
      repoName: _ghRepoController.text.trim(),
      branch: _ghBranchController.text.trim(),
    );
    if (mounted && widget.controller.isGitHubConnected) {
      final status = widget.controller.gitHubStatus;
      if (status?.repoName != null && status!.repoName!.isNotEmpty) {
        _ghRepoController.text = status.repoName!;
      }
      unawaited(_loadGitHubRepos());
    }
  }

  Future<void> _showCreateGitHubRepoDialog(StudioLocalizations l10n) async {
    final nameCtrl = TextEditingController(
      text: widget.controller.derivedCloudflareProjectName.isNotEmpty
          ? widget.controller.derivedCloudflareProjectName
          : 'my-asan-site',
    );
    var isPrivate = false;
    final created = await showDialog<GitHubRepoSummary>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(l10n.t('publish.ghCreateRepoTitle')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: nameCtrl,
                textDirection: TextDirection.ltr,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.t('publish.ghCreateRepoNameLabel'),
                  hintText: 'my-asan-site',
                ),
              ),
              const SizedBox(height: StudioSpacing.sm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: isPrivate,
                onChanged: (v) => setDialogState(() => isPrivate = v),
                title: Text(l10n.t('publish.ghCreateRepoPrivateLabel')),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(l10n.t('app.cancel')),
            ),
            FilledButton(
              onPressed: () async {
                final repo = nameCtrl.text.trim();
                if (repo.isEmpty) return;
                final result = await widget.controller.createGitHubRepository(
                  repoName: repo,
                  isPrivate: isPrivate,
                );
                if (ctx.mounted) {
                  Navigator.of(ctx).pop(result);
                }
              },
              child: Text(l10n.t('publish.ghCreateRepoSubmit')),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    if (created != null && mounted) {
      setState(() {
        _ghRepoController.text = created.fullName;
        _ghRepos = [
          created,
          ..._ghRepos.where((r) => r.fullName != created.fullName),
        ];
      });
    }
  }

  Future<void> _submitArvanConnect(StudioLocalizations l10n) async {
    final ak = _arvanAccessController.text.trim();
    final sk = _arvanSecretController.text.trim();
    if (ak.isEmpty || sk.isEmpty) {
      widget.controller.showMessage(
        l10n.t('publish.arvanKeysRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.connectArvan(
      accessKey: ak,
      secretKey: sk,
      bucketName: _arvanBucketController.text.trim(),
      region: _arvanRegion,
      endpoint: _arvanCustomRegion ? _arvanEndpointController.text.trim() : null,
    );
    if (mounted && widget.controller.isArvanConnected) {
      _arvanAccessController.clear();
      _arvanSecretController.clear();
    }
  }

  FtpCredentials? _buildFtpCredentials({bool requirePassword = true}) {
    final host = _ftpHostController.text.trim();
    final user = _ftpUserController.text.trim();
    final pass = _ftpPassController.text;
    final port = int.tryParse(_ftpPortController.text.trim()) ?? 21;
    final path = _ftpPathController.text.trim().isEmpty
        ? '/public_html'
        : _ftpPathController.text.trim();
    final pubUrl = _ftpUrlController.text.trim();
    if (host.isEmpty || user.isEmpty) {
      return null;
    }
    if (requirePassword && pass.isEmpty) {
      return null;
    }
    return FtpCredentials(
      host: host,
      port: port,
      username: user,
      password: pass,
      remotePath: path,
      useFtps: _ftpUseFtps,
      publicUrl: pubUrl.isEmpty ? null : pubUrl,
    );
  }

  Future<void> _submitFtpConnect(StudioLocalizations l10n) async {
    final creds = _buildFtpCredentials(requirePassword: true);
    if (creds == null) {
      widget.controller.showMessage(
        l10n.t('publish.ftpRequired'),
        isError: true,
      );
      return;
    }
    await widget.controller.connectFtp(creds);
    if (mounted && widget.controller.isFtpConfigured) {
      _ftpPassController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l10n = context.l10n;
        _hydrateHostFields();
        final selectedId = controller.selectedPublishProviderId;
        final providers = PublishingController.localizedProviders(l10n);
        final progress = controller.publishProgressMessage;
        final error = controller.publishError;
        final lastResult = controller.lastPublishResult;
        final cfUrl = _parseHttpUri(
          controller.publishedUrlForProvider('cloudflare-pages'),
        );
        final ghUrl = _parseHttpUri(
          controller.publishedUrlForProvider('github-pages'),
        );
        final arvanUrl = _parseHttpUri(
          controller.publishedUrlForProvider('arvan-cloud'),
        );
        final ftpUrl = _parseHttpUri(controller.publishedUrlForProvider('ftp'));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            StudioPageHeader(
              title: l10n.t('publish.title'),
              subtitle: l10n.t('publish.subtitle'),
            ),
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.xs,
              children: [
                for (final provider in providers)
                  ChoiceChip(
                    label: Text(provider.name),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    selected: provider.id == selectedId,
                    onSelected: controller.busy
                        ? null
                        : (_) {
                            controller.selectPublishProvider(provider.id);
                          },
                  ),
              ],
            ),
            const SizedBox(height: StudioSpacing.sm),
            switch (selectedId) {
              'github-pages' => _buildGitHubCard(
                context: context,
                l10n: l10n,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: ghUrl,
                hasPublishedUrl: ghUrl != null,
              ),
              'arvan-cloud' => _buildArvanCard(
                context: context,
                l10n: l10n,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: arvanUrl,
                hasPublishedUrl: arvanUrl != null,
              ),
              'ftp' => _buildFtpCard(
                context: context,
                l10n: l10n,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: ftpUrl,
                hasPublishedUrl: ftpUrl != null,
              ),
              _ => _buildCloudflareCard(
                context: context,
                l10n: l10n,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: cfUrl,
                hasPublishedUrl: cfUrl != null,
              ),
            },
          ],
        );
      },
    );
  }

  Widget _buildCloudflareCard({
    required BuildContext context,
    required StudioLocalizations l10n,
    required StudioController controller,
    required String? progress,
    required String? error,
    required CloudflarePublishResult? lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final theme = Theme.of(context);
    final status = controller.cloudflareStatus;
    final connected = status?.authenticated == true;
    final accounts = status?.accounts ?? const [];
    final accountName = status?.accountName?.trim();
    final projects = controller.cloudflareProjects;
    final rawProjectInput = _cfProjectController.text.trim();
    final sanitizedProject = PublishingController.normalizeCloudflareProjectName(
      rawProjectInput.isNotEmpty
          ? rawProjectInput
          : (status?.projectName ?? controller.derivedCloudflareProjectName),
      fallbackSeed: controller.content?.site.name ?? 'asan-site',
    );
    final authBadgeText =
        status?.authMode == 'api_token' ? l10n.t('publish.tokenLabel') : 'OAuth';

    return StudioSectionCard(
      title: l10n.t('publish.providerCloudflare'),
      subtitle: connected && accountName != null && accountName.isNotEmpty
          ? l10n.tf('publish.activeAccount', {
              'name': accountName,
              'mode': authBadgeText,
            })
          : l10n.t('publish.cfSubtitle'),
      icon: Icons.cloud_outlined,
      trailing: StudioStatusBadge(
        label: connected
            ? l10n.t('publish.connected')
            : l10n.t('publish.notConnected'),
        tone: connected ? StudioTone.success : StudioTone.neutral,
        icon: connected
            ? Icons.cloud_done_outlined
            : Icons.cloud_off_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildSharedAlerts(progress: progress, error: error),
          if (!connected) ...[
            _GoogleFallbackPublishBox(
              controller: controller,
              buttonKey: const ValueKey('cf_fallback_publish_btn'),
              publishButtonLabel: l10n.t('publish.fallbackCloudflareBtn'),
              onPublish: controller.publishCloudflareFallback,
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          if (!connected && _cfShowOptions) ...[
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.xs,
              children: [
                if (controller.cloudflareOAuthConfigured)
                  ChoiceChip(
                    label: Text(l10n.t('publish.oauthChip')),
                    selected: !_cfUseTokenAuth,
                    onSelected: controller.busy
                        ? null
                        : (_) => setState(() => _cfUseTokenAuth = false),
                  ),
                ChoiceChip(
                  label: Text(l10n.t('publish.apiTokenChip')),
                  selected: _cfUseTokenAuth,
                  onSelected: controller.busy
                      ? null
                      : (_) => setState(() => _cfUseTokenAuth = true),
                ),
              ],
            ),
            const SizedBox(height: StudioSpacing.md),
            if (_cfUseTokenAuth) ...[
              TextField(
                controller: _cfTokenController,
                enabled: !controller.busy,
                obscureText: _cfObscureToken,
                decoration: InputDecoration(
                  labelText: l10n.t('publish.tokenLabel'),
                  hintText: 'Cloudflare API Token',
                  suffixIcon: IconButton(
                    tooltip: _cfObscureToken
                        ? l10n.t('app.show')
                        : l10n.t('app.hide'),
                    icon: Icon(
                      _cfObscureToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _cfObscureToken = !_cfObscureToken),
                  ),
                ),
                onSubmitted: (_) => _submitCloudflareTokenConnect(l10n),
              ),
              const SizedBox(height: StudioSpacing.sm),
              _TokenGuideBox(
                title: l10n.t('publish.cfTokenGuideTitle'),
                steps: [
                  l10n.t('publish.cfTokenStep1'),
                  l10n.t('publish.cfTokenStep2'),
                  l10n.t('publish.cfTokenStep3'),
                ],
                actionLabel: l10n.t('publish.cfCreateTokenLink'),
                onOpenGuide: () => launchUrl(
                  Uri.parse('https://dash.cloudflare.com/profile/api-tokens'),
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
            ],
          ],
          if (_cfShowOptions && connected && accounts.length > 1) ...[
            DropdownButtonFormField<String>(
              initialValue: accounts.any((a) => a.id == status?.accountId)
                  ? status!.accountId
                  : accounts.first.id,
              decoration: InputDecoration(
                labelText: l10n.t('publish.cfAccountLabel'),
              ),
              items: [
                for (final account in accounts)
                  DropdownMenuItem(
                    value: account.id,
                    child: Text(
                      account.name.isNotEmpty ? account.name : account.id,
                    ),
                  ),
              ],
              onChanged: controller.busy
                  ? null
                  : (accountId) {
                      if (accountId != null &&
                          accountId != status?.accountId) {
                        controller.selectCloudflareAccount(accountId);
                      }
                    },
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          if (_cfShowOptions)
            TextField(
              controller: _cfProjectController,
              enabled: !controller.busy,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.t('publish.cfProjectLabel'),
                hintText: l10n.t('publish.cfProjectHint'),
              ),
            ),
          if (_cfShowOptions && connected && projects.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.xs),
            Wrap(
              spacing: StudioSpacing.xs,
              runSpacing: StudioSpacing.xs,
              children: [
                for (final project in projects.take(6))
                  ActionChip(
                    label: Text(project.name),
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.busy
                        ? null
                        : () {
                            setState(() {
                              _cfProjectController.text = project.name;
                            });
                          },
                  ),
              ],
            ),
          ],
          const SizedBox(height: StudioSpacing.md),
          if (hasPublishedUrl && url != null)
            _DestinationPreviewBox(
              label: l10n.t('publish.cfLiveUrlLabel'),
              value: url.toString(),
            )
          else if (sanitizedProject.isNotEmpty)
            _PendingDestinationNoteBox(
              title: l10n.tf('publish.cfPendingTitle', {
                'name': sanitizedProject,
              }),
              message: l10n.t('publish.cfPendingDesc'),
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!connected && _cfShowOptions && !_cfUseTokenAuth)
                FilledButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.connectCloudflare,
                  icon: const Icon(Icons.cloud_outlined),
                  label: Text(l10n.t('publish.connectOAuth')),
                ),
              if (!connected && _cfShowOptions && _cfUseTokenAuth)
                FilledButton.icon(
                  onPressed: controller.busy
                      ? null
                      : () => _submitCloudflareTokenConnect(l10n),
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: Text(l10n.t('publish.connectToken')),
                ),
              if (connected)
                FilledButton.icon(
                  onPressed: controller.canPublishCloudflareProduction
                      ? () => controller.publishCloudflare(
                          'production',
                          projectName: _cfProjectController.text.trim(),
                        )
                      : null,
                  icon: const Icon(Icons.rocket_launch_outlined),
                  label: Text(l10n.t('publish.publishProduction')),
                ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: Text(l10n.t('publish.downloadZip')),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.disconnectCloudflare,
                  icon: const Icon(Icons.link_off_rounded),
                  label: Text(l10n.t('publish.disconnect')),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.t('publish.openLiveUrl')),
                ),
              TextButton(
                onPressed: controller.busy
                    ? null
                    : () => setState(() {
                        _cfShowOptions = !_cfShowOptions;
                        if (!_cfShowOptions &&
                            controller.cloudflareOAuthConfigured) {
                          _cfUseTokenAuth = false;
                        }
                      }),
                child: Text(
                  _cfShowOptions
                      ? l10n.t('publish.hideOptions')
                      : l10n.t('publish.advancedOptions'),
                ),
              ),
            ],
          ),
          if (!connected &&
              !_cfUseTokenAuth &&
              controller.hasPendingCloudflareAuth) ...[
            const SizedBox(height: StudioSpacing.lg),
            Container(
              padding: const EdgeInsets.all(StudioSpacing.md),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: StudioRadius.medium,
                border: Border.all(
                  color: theme.colorScheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.t('publish.cfManualOAuthTitle'),
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  Text(
                    l10n.t('publish.cfManualOAuthDesc'),
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  TextField(
                    controller: _callbackController,
                    enabled: !controller.busy,
                    decoration: InputDecoration(
                      labelText: l10n.t('publish.cfManualOAuthLabel'),
                      hintText: 'https://.../oauth/callback?code=...&state=...',
                    ),
                    onSubmitted: (_) => _submitCallback(l10n),
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.sm,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: controller.busy
                            ? null
                            : () => _submitCallback(l10n),
                        icon: const Icon(Icons.check_rounded),
                        label: Text(l10n.t('publish.cfManualOAuthBtn')),
                      ),
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : () {
                                _callbackController.clear();
                                controller.cancelPendingCloudflareAuth();
                              },
                        child: Text(l10n.t('app.cancel')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (lastResult != null &&
              (lastResult.providerId == null ||
                  lastResult.providerId == 'cloudflare-pages'))
            _buildResultSection(
              l10n: l10n,
              lastResult: lastResult,
              url: url,
              hasPublishedUrl: hasPublishedUrl,
            ),
        ],
      ),
    );
  }

  Widget _buildGitHubCard({
    required BuildContext context,
    required StudioLocalizations l10n,
    required StudioController controller,
    required String? progress,
    required String? error,
    required CloudflarePublishResult? lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = controller.gitHubStatus;
    final connected = status?.connected == true;
    final owner = status?.username ?? '';
    final repoInput = _ghRepoController.text.trim().isNotEmpty
        ? _ghRepoController.text.trim()
        : (status?.repoName ?? controller.derivedCloudflareProjectName);
    final resolvedTarget = owner.isNotEmpty
        ? GitHubPagesPublisher.resolveTargetOwnerAndRepo(
            repoInput,
            defaultOwner: owner,
            fallbackSlug: controller.derivedCloudflareProjectName.isNotEmpty
                ? controller.derivedCloudflareProjectName
                : 'asan-studio-site',
          )
        : (
            owner: '',
            repo: GitHubPagesPublisher.normalizeRepoName(repoInput),
          );
    final targetDisplay = resolvedTarget.owner.isNotEmpty
        ? '${resolvedTarget.owner}/${resolvedTarget.repo}'
        : resolvedTarget.repo;
    final branch = _ghBranchController.text.trim().isNotEmpty
        ? _ghBranchController.text.trim()
        : 'gh-pages';

    final filterLower = _ghRepoFilterController.text.trim().toLowerCase();
    final filteredRepos = _ghRepos.where((r) {
      if (filterLower.isEmpty) return true;
      return r.fullName.toLowerCase().contains(filterLower) ||
          r.description.toLowerCase().contains(filterLower);
    }).toList();

    return StudioSectionCard(
      title: l10n.t('publish.providerGitHub'),
      subtitle: connected && owner.isNotEmpty
          ? l10n.tf('publish.ghConnectedAccount', {'name': '@$owner'})
          : l10n.t('publish.ghSubtitle'),
      icon: Icons.code_rounded,
      trailing: StudioStatusBadge(
        label: connected
            ? l10n.t('publish.connected')
            : l10n.t('publish.notConnected'),
        tone: connected ? StudioTone.success : StudioTone.neutral,
        icon: connected
            ? Icons.check_circle_outline_rounded
            : Icons.link_off_rounded,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildSharedAlerts(progress: progress, error: error),
          if (!connected) ...[
            _GoogleFallbackPublishBox(
              controller: controller,
              buttonKey: const ValueKey('gh_fallback_publish_btn'),
              publishButtonLabel: l10n.t('publish.fallbackGitHubBtn'),
              onPublish: controller.publishGitHubFallback,
            ),
            const SizedBox(height: StudioSpacing.md),
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.xs,
              children: [
                ChoiceChip(
                  label: Text(l10n.t('publish.ghModeOAuth')),
                  selected: _ghAuthMode == 'oauth',
                  onSelected: controller.busy
                      ? null
                      : (_) => setState(() => _ghAuthMode = 'oauth'),
                ),
                ChoiceChip(
                  label: Text(l10n.t('publish.ghModeToken')),
                  selected: _ghAuthMode == 'token',
                  onSelected: controller.busy
                      ? null
                      : (_) => setState(() => _ghAuthMode = 'token'),
                ),
                ChoiceChip(
                  label: Text(l10n.t('publish.ghModeUsername')),
                  selected: _ghAuthMode == 'username',
                  onSelected: controller.busy
                      ? null
                      : (_) => setState(() => _ghAuthMode = 'username'),
                ),
              ],
            ),
            const SizedBox(height: StudioSpacing.md),
            if (_ghAuthMode == 'oauth') ...[
              if (!controller.gitHubOAuthConfigured) ...[
                Container(
                  padding: const EdgeInsets.all(StudioSpacing.md),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: StudioRadius.medium,
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.t('publish.ghOAuthNotConfiguredHint'),
                        style: theme.textTheme.bodySmall,
                      ),
                      if ((controller.gitHubOAuthCallbackUrl ?? '').isNotEmpty) ...[
                        const SizedBox(height: StudioSpacing.xs),
                        SelectableText(
                          controller.gitHubOAuthCallbackUrl!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: StudioSpacing.md),
              ],
            ] else if (_ghAuthMode == 'token') ...[
              TextField(
                key: const ValueKey('gh_token_input'),
                controller: _ghTokenController,
                enabled: !controller.busy,
                obscureText: _ghObscureToken,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('publish.ghTokenLabel'),
                  hintText: l10n.t('publish.ghTokenHint'),
                  prefixIcon: const Icon(Icons.vpn_key_outlined),
                  suffixIcon: IconButton(
                    tooltip: _ghObscureToken
                        ? l10n.t('app.show')
                        : l10n.t('app.hide'),
                    icon: Icon(
                      _ghObscureToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _ghObscureToken = !_ghObscureToken),
                  ),
                ),
                onSubmitted: (_) => _submitGitHubTokenConnect(l10n),
              ),
              const SizedBox(height: StudioSpacing.md),
            ] else ...[
              TextField(
                key: const ValueKey('gh_username_input'),
                controller: _ghUserController,
                enabled: !controller.busy,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: l10n.t('publish.ghUsernameLabel'),
                  hintText: l10n.t('publish.ghUsernameHint'),
                  prefixIcon: const Icon(Icons.alternate_email_rounded),
                ),
                onSubmitted: (_) => _submitGitHubConnect(l10n),
              ),
              const SizedBox(height: StudioSpacing.md),
            ],
          ] else ...[
            if (!controller.hasGitHubToken) ...[
              Container(
                padding: const EdgeInsets.all(StudioSpacing.sm),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: StudioRadius.medium,
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: StudioSpacing.sm),
                    Expanded(
                      child: Text(
                        l10n.t('publish.ghPublicUsernameReadOnlyNote'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (controller.gitHubOAuthConfigured)
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : () => _submitGitHubOAuthConnect(l10n),
                        child: Text(l10n.t('publish.ghSignInBtn')),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: StudioSpacing.md),
            ],
            Container(
              padding: const EdgeInsets.all(StudioSpacing.md),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: StudioRadius.medium,
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.bookmarks_outlined,
                        size: 18,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: StudioSpacing.xs),
                      Expanded(
                        child: Text(
                          l10n.t('publish.ghSelectRepoTitle'),
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (controller.hasGitHubToken)
                        TextButton.icon(
                          onPressed: controller.busy
                              ? null
                              : () => _showCreateGitHubRepoDialog(l10n),
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: Text(l10n.t('publish.ghNewRepoBtn')),
                        ),
                      IconButton(
                        tooltip: l10n.t('themeImport.refreshRepos'),
                        onPressed: (controller.busy || _ghLoadingRepos)
                            ? null
                            : _loadGitHubRepos,
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                      ),
                    ],
                  ),
                  if (_ghLoadingRepos)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: StudioSpacing.sm),
                      child: LinearProgressIndicator(),
                    )
                  else if (_ghRepoLoadError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: StudioSpacing.xs),
                      child: Text(
                        _ghRepoLoadError!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.error,
                        ),
                      ),
                    )
                  else ...[
                    const SizedBox(height: StudioSpacing.xs),
                    TextField(
                      key: const ValueKey('gh_repo_filter_input'),
                      controller: _ghRepoFilterController,
                      enabled: !controller.busy,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search, size: 18),
                        hintText: l10n.t('publish.ghSearchReposHint'),
                        isDense: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: StudioSpacing.xs),
                    if (filteredRepos.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: StudioSpacing.sm,
                        ),
                        child: Text(
                          l10n.t('publish.ghNoReposMatch'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 200),
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filteredRepos.length,
                          itemBuilder: (ctx, idx) {
                            final r = filteredRepos[idx];
                            final selected =
                                _ghRepoController.text.trim().toLowerCase() ==
                                    r.fullName.toLowerCase() ||
                                targetDisplay.toLowerCase() ==
                                    r.fullName.toLowerCase();
                            return ListTile(
                              dense: true,
                              selected: selected,
                              shape: RoundedRectangleBorder(
                                borderRadius: StudioRadius.small,
                              ),
                              leading: Icon(
                                r.isPrivate
                                    ? Icons.lock_outline_rounded
                                    : Icons.public_rounded,
                                size: 18,
                                color: r.isPrivate
                                    ? scheme.primary
                                    : scheme.onSurfaceVariant,
                              ),
                              title: Text(
                                r.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.ltr,
                              ),
                              subtitle: Text(
                                '${r.isPrivate ? l10n.t('themeImport.privateBadge') : l10n.t('publish.ghPublicBadge')} · ${r.defaultBranch}',
                                style: theme.textTheme.labelSmall,
                              ),
                              trailing: selected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: scheme.primary,
                                    )
                                  : null,
                              onTap: controller.busy
                                  ? null
                                  : () {
                                      setState(() {
                                        _ghRepoController.text = r.fullName;
                                      });
                                      controller.selectGitHubRepository(
                                        r.fullName,
                                      );
                                    },
                            );
                          },
                        ),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          TextButton(
            onPressed: controller.busy
                ? null
                : () => setState(() => _ghShowOptions = !_ghShowOptions),
            child: Text(
              _ghShowOptions
                  ? l10n.t('publish.hideOptions')
                  : l10n.t('publish.advancedOptions'),
            ),
          ),
          if (_ghShowOptions) ...[
            TextField(
              key: const ValueKey('gh_repo_input'),
              controller: _ghRepoController,
              enabled: !controller.busy,
              textDirection: TextDirection.ltr,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.t('publish.githubRepoLabel'),
                hintText: 'owner/my-site',
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
            TextField(
              controller: _ghBranchController,
              enabled: !controller.busy,
              textDirection: TextDirection.ltr,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.t('publish.githubBranchLabel'),
                hintText: 'gh-pages',
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          if (hasPublishedUrl && url != null)
            _DestinationPreviewBox(
              label: l10n.t('publish.ghLiveUrlLabel'),
              value: url.toString(),
            )
          else
            _PendingDestinationNoteBox(
              title: l10n.tf('publish.ghPendingTitle', {
                'target': targetDisplay,
                'branch': branch,
              }),
              message: l10n.t('publish.ghPendingDesc'),
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              if (!connected && _ghAuthMode == 'oauth')
                FilledButton.icon(
                  key: const ValueKey('gh_oauth_signin_btn'),
                  onPressed: controller.busy
                      ? null
                      : () => _submitGitHubOAuthConnect(l10n),
                  icon: const Icon(Icons.login_rounded),
                  label: Text(l10n.t('publish.ghSignInBtn')),
                ),
              if (!connected && _ghAuthMode == 'token')
                FilledButton.icon(
                  key: const ValueKey('gh_token_connect_btn'),
                  onPressed: controller.busy
                      ? null
                      : () => _submitGitHubTokenConnect(l10n),
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: Text(l10n.t('publish.connectToken')),
                ),
              if (!connected && _ghAuthMode == 'username')
                FilledButton.icon(
                  key: const ValueKey('gh_username_connect_btn'),
                  onPressed: controller.busy
                      ? null
                      : () => _submitGitHubConnect(l10n),
                  icon: const Icon(Icons.login_rounded),
                  label: Text(l10n.t('publish.ghConnectBtn')),
                ),
              if (connected)
                FilledButton.icon(
                  onPressed: controller.canPublishGitHub
                      ? () => controller.publishGitHub(
                          repoName: _ghRepoController.text.trim(),
                          branch: branch,
                        )
                      : null,
                  icon: const Icon(Icons.rocket_launch_outlined),
                  label: Text(l10n.t('publish.publishGitHub')),
                ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: Text(l10n.t('publish.downloadZip')),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : () async {
                          await controller.disconnectGitHub();
                          if (mounted) {
                            setState(() {
                              _ghRepos = const [];
                              _ghRepoLoadError = null;
                            });
                          }
                        },
                  icon: const Icon(Icons.link_off_rounded),
                  label: Text(l10n.t('publish.disconnect')),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.t('publish.openLiveUrl')),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'github-pages')
            _buildResultSection(
              l10n: l10n,
              lastResult: lastResult,
              url: url,
              hasPublishedUrl: hasPublishedUrl,
            ),
        ],
      ),
    );
  }

  Widget _buildArvanCard({
    required BuildContext context,
    required StudioLocalizations l10n,
    required StudioController controller,
    required String? progress,
    required String? error,
    required CloudflarePublishResult? lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final status = controller.arvanStatus;
    final connected = status?.connected == true;
    final bucket = ArvanCloudPublisher.normalizeBucketName(
      _arvanBucketController.text.trim().isNotEmpty
          ? _arvanBucketController.text.trim()
          : (status?.bucketName ?? controller.derivedCloudflareProjectName),
    );
    final endpoint = _arvanCustomRegion
        ? _arvanEndpointController.text.trim()
        : 's3.$_arvanRegion.arvanstorage.ir';

    return StudioSectionCard(
      title: l10n.t('publish.providerArvan'),
      subtitle: connected && (status?.accessKeyPreview?.isNotEmpty ?? false)
          ? l10n.tf('publish.arvanConnectedKey', {
              'key': status!.accessKeyPreview!,
            })
          : l10n.t('publish.arvanSubtitle'),
      icon: Icons.cloud_queue_rounded,
      trailing: StudioStatusBadge(
        label: connected
            ? l10n.t('publish.connected')
            : l10n.t('publish.notConnected'),
        tone: connected ? StudioTone.success : StudioTone.neutral,
        icon: connected
            ? Icons.cloud_done_outlined
            : Icons.cloud_off_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildSharedAlerts(progress: progress, error: error),
          if (!connected) ...[
            TextField(
              controller: _arvanAccessController,
              enabled: !controller.busy,
              decoration: InputDecoration(
                labelText: l10n.t('publish.arvanAccessKey'),
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
            TextField(
              controller: _arvanSecretController,
              enabled: !controller.busy,
              obscureText: true,
              decoration: InputDecoration(
                labelText: l10n.t('publish.arvanSecretKey'),
              ),
            ),
            const SizedBox(height: StudioSpacing.sm),
            _TokenGuideBox(
              title: l10n.t('publish.arvanGuideTitle'),
              steps: [
                l10n.t('publish.arvanStep1'),
                l10n.t('publish.arvanStep2'),
              ],
              actionLabel: l10n.t('publish.arvanPanelLink'),
              onOpenGuide: () =>
                  launchUrl(Uri.parse('https://panel.arvancloud.ir/')),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          DropdownButtonFormField<String>(
            initialValue: _arvanCustomRegion ? 'custom' : _arvanRegion,
            decoration: InputDecoration(
              labelText: l10n.t('publish.arvanRegion'),
            ),
            items: [
              for (final preset in ArvanCloudPublisher.presets)
                DropdownMenuItem(
                  value: preset.region,
                  child: Text(preset.label),
                ),
              DropdownMenuItem(
                value: 'custom',
                child: Text(l10n.t('publish.arvanCustomRegion')),
              ),
            ],
            onChanged: controller.busy
                ? null
                : (val) {
                    if (val == null) return;
                    setState(() {
                      if (val == 'custom') {
                        _arvanCustomRegion = true;
                      } else {
                        _arvanCustomRegion = false;
                        _arvanRegion = val;
                      }
                    });
                  },
          ),
          if (_arvanCustomRegion) ...[
            const SizedBox(height: StudioSpacing.md),
            TextField(
              controller: _arvanEndpointController,
              enabled: !controller.busy,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.t('publish.arvanEndpoint'),
                hintText: 's3.ir-thr-at1.arvanstorage.ir',
              ),
            ),
          ],
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _arvanBucketController,
            enabled: !controller.busy,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: l10n.t('publish.arvanBucket'),
              hintText: 'my-site-bucket',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          if (hasPublishedUrl && url != null)
            _DestinationPreviewBox(
              label: l10n.t('publish.arvanLiveUrlLabel'),
              value: url.toString(),
            )
          else
            _PendingDestinationNoteBox(
              title: l10n.tf('publish.arvanPendingTitle', {
                'bucket': bucket,
                'endpoint': endpoint,
              }),
              message: l10n.t('publish.arvanPendingDesc'),
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              if (!connected)
                FilledButton.icon(
                  onPressed: controller.busy
                      ? null
                      : () => _submitArvanConnect(l10n),
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: Text(l10n.t('publish.connectArvan')),
                ),
              FilledButton.icon(
                onPressed: controller.canPublishArvan
                    ? () => controller.publishArvan(
                        bucketName: _arvanBucketController.text.trim(),
                        region: _arvanRegion,
                        endpoint: _arvanCustomRegion
                            ? _arvanEndpointController.text.trim()
                            : null,
                      )
                    : null,
                icon: const Icon(Icons.rocket_launch_outlined),
                label: Text(l10n.t('publish.publishArvan')),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: Text(l10n.t('publish.downloadZip')),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.disconnectArvan,
                  icon: const Icon(Icons.link_off_rounded),
                  label: Text(l10n.t('publish.disconnect')),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.t('publish.openLiveUrl')),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'arvan-cloud')
            _buildResultSection(
              l10n: l10n,
              lastResult: lastResult,
              url: url,
              hasPublishedUrl: hasPublishedUrl,
            ),
        ],
      ),
    );
  }

  Widget _buildFtpCard({
    required BuildContext context,
    required StudioLocalizations l10n,
    required StudioController controller,
    required String? progress,
    required String? error,
    required CloudflarePublishResult? lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final status = controller.ftpStatus;
    final configured = status?.configured == true;

    return StudioSectionCard(
      title: l10n.t('publish.providerFtp'),
      subtitle: configured
          ? l10n.tf('publish.ftpConfiguredServer', {
              'host': status!.host,
              'port': '${status.port}',
              'path': status.remotePath,
            })
          : l10n.t('publish.ftpSubtitle'),
      icon: Icons.storage_rounded,
      trailing: StudioStatusBadge(
        label: configured
            ? l10n.t('publish.ftpConfiguredBadge')
            : l10n.t('publish.notConnected'),
        tone: configured ? StudioTone.success : StudioTone.neutral,
        icon: configured
            ? Icons.check_circle_outline_rounded
            : Icons.settings_ethernet_rounded,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildSharedAlerts(progress: progress, error: error),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _ftpHostController,
                  enabled: !controller.busy,
                  decoration: InputDecoration(
                    labelText: l10n.t('publish.ftpHost'),
                    hintText: 'ftp.example.com',
                  ),
                ),
              ),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(
                flex: 1,
                child: TextField(
                  controller: _ftpPortController,
                  enabled: !controller.busy,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.t('publish.ftpPort'),
                    hintText: '21',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpUserController,
            enabled: !controller.busy,
            decoration: InputDecoration(
              labelText: l10n.t('publish.ftpUser'),
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpPassController,
            enabled: !controller.busy,
            obscureText: true,
            decoration: InputDecoration(
              labelText: configured
                  ? l10n.t('publish.ftpPassUpdate')
                  : l10n.t('publish.ftpPass'),
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpPathController,
            enabled: !controller.busy,
            decoration: InputDecoration(
              labelText: l10n.t('publish.ftpPath'),
              hintText: '/public_html',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpUrlController,
            enabled: !controller.busy,
            decoration: InputDecoration(
              labelText: l10n.t('publish.ftpPublicUrlLabel'),
              hintText: 'https://example.com',
            ),
          ),
          const SizedBox(height: StudioSpacing.xs),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.t('publish.ftpTls')),
            value: _ftpUseFtps,
            onChanged: controller.busy
                ? null
                : (v) => setState(() => _ftpUseFtps = v),
          ),
          if (hasPublishedUrl && url != null) ...[
            const SizedBox(height: StudioSpacing.sm),
            _DestinationPreviewBox(
              label: l10n.t('publish.ftpLiveUrlLabel'),
              value: url.toString(),
            ),
          ],
          const SizedBox(height: StudioSpacing.sm),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              FilledButton.tonalIcon(
                onPressed: controller.busy
                    ? null
                    : () => _submitFtpConnect(l10n),
                icon: const Icon(Icons.verified_user_outlined),
                label: Text(l10n.t('publish.connectFtp')),
              ),
              FilledButton.icon(
                onPressed: (!controller.busy &&
                        !controller.saving &&
                        controller.content != null &&
                        (controller.canPublishFtp ||
                            _buildFtpCredentials(requirePassword: true) !=
                                null))
                    ? () => controller.publishFtp(
                        overrideCredentials: _buildFtpCredentials(
                          requirePassword: true,
                        ),
                      )
                    : null,
                icon: const Icon(Icons.rocket_launch_outlined),
                label: Text(l10n.t('publish.publishFtp')),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: Text(l10n.t('publish.downloadZip')),
              ),
              if (configured)
                TextButton.icon(
                  onPressed: controller.busy ? null : controller.disconnectFtp,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: Text(l10n.t('publish.disconnect')),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: Text(l10n.t('publish.openLiveUrl')),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'ftp')
            _buildResultSection(
              l10n: l10n,
              lastResult: lastResult,
              url: url,
              hasPublishedUrl: hasPublishedUrl,
            ),
        ],
      ),
    );
  }

  List<Widget> _buildSharedAlerts({
    required String? progress,
    required String? error,
  }) {
    return [
      if (progress != null) ...[
        StudioAlertBanner(
          tone: StudioTone.info,
          loading: true,
          message: progress,
        ),
        const SizedBox(height: StudioSpacing.md),
      ],
      if (error != null) ...[
        StudioAlertBanner(
          tone: StudioTone.danger,
          message: error,
          onDismiss: widget.controller.clearPublishError,
        ),
        const SizedBox(height: StudioSpacing.md),
      ],
    ];
  }

  Widget _buildResultSection({
    required StudioLocalizations l10n,
    required CloudflarePublishResult lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final statsParts = <String>[];
    if (lastResult.totalFiles != null) {
      statsParts.add(
        l10n.tf('publish.statTotal', {'count': '${lastResult.totalFiles}'}),
      );
    }
    if (lastResult.uploadedFiles != null) {
      statsParts.add(
        l10n.tf('publish.statUploaded', {
          'count': '${lastResult.uploadedFiles}',
        }),
      );
    }
    if (lastResult.unchangedFiles != null) {
      statsParts.add(
        l10n.tf('publish.statUnchanged', {
          'count': '${lastResult.unchangedFiles}',
        }),
      );
    }
    if (lastResult.deletedFiles != null && lastResult.deletedFiles! > 0) {
      statsParts.add(
        l10n.tf('publish.statDeleted', {
          'count': '${lastResult.deletedFiles}',
        }),
      );
    }

    final baseMessage =
        lastResult.message ?? l10n.t('publish.resultDefaultMsg');
    final fullMessage = statsParts.isEmpty
        ? baseMessage
        : '$baseMessage\n${statsParts.join(' • ')}';

    return Padding(
      padding: const EdgeInsets.only(top: StudioSpacing.lg),
      child: StudioAlertBanner(
        tone: lastResult.verified ? StudioTone.success : StudioTone.info,
        title: lastResult.projectName != null
            ? l10n.tf('publish.resultDestination', {
                'name': lastResult.projectName!,
              })
            : l10n.t('publish.resultTitle'),
        message: fullMessage,
        actions: [
          if (hasPublishedUrl && url != null)
            OutlinedButton.icon(
              onPressed: () => launchUrl(url),
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(lastResult.url),
            ),
        ],
      ),
    );
  }
}

class _GoogleFallbackPublishBox extends StatelessWidget {
  final StudioController controller;
  final Key buttonKey;
  final String publishButtonLabel;
  final Future<void> Function() onPublish;

  const _GoogleFallbackPublishBox({
    required this.controller,
    required this.buttonKey,
    required this.publishButtonLabel,
    required this.onPublish,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final email = controller.accountEmail;
    final signedIn = email != null && email.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(StudioSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.25),
        borderRadius: StudioRadius.medium,
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.verified_user_outlined,
                size: StudioIconSize.md,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: StudioSpacing.sm),
              Expanded(
                child: Text(
                  l10n.t('publish.fallbackCardTitle'),
                  style: theme.textTheme.titleSmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: StudioSpacing.xs),
          Text(
            signedIn
                ? l10n.tf('publish.fallbackSignedInAs', {'email': email})
                : l10n.t('publish.fallbackCardSubtitle'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              if (!signedIn)
                FilledButton.tonalIcon(
                  key: buttonKey,
                  onPressed: controller.busy
                      ? null
                      : () => showGoogleAccountSignInDialog(context, controller),
                  icon: const Icon(Icons.account_circle_outlined, size: 18),
                  label: Text(l10n.t('publish.fallbackSignInFirst')),
                )
              else ...[
                FilledButton.tonalIcon(
                  key: buttonKey,
                  onPressed: controller.busy || controller.content == null
                      ? null
                      : onPublish,
                  icon: const Icon(Icons.rocket_launch_outlined, size: 18),
                  label: Text(publishButtonLabel),
                ),
                TextButton(
                  onPressed: controller.busy
                      ? null
                      : () => showGoogleAccountSignInDialog(context, controller),
                  child: Text(l10n.t('app.edit')),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _TokenGuideBox extends StatelessWidget {
  final String title;
  final List<String> steps;
  final String actionLabel;
  final VoidCallback onOpenGuide;

  const _TokenGuideBox({
    required this.title,
    required this.steps,
    required this.actionLabel,
    required this.onOpenGuide,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(StudioSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.help_outline_rounded,
                size: StudioIconSize.sm,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: StudioSpacing.xs),
              Expanded(
                child: Text(title, style: theme.textTheme.titleSmall),
              ),
            ],
          ),
          const SizedBox(height: StudioSpacing.xs),
          for (final step in steps)
            Padding(
              padding: const EdgeInsets.only(bottom: StudioSpacing.xxs),
              child: Text(step, style: theme.textTheme.bodySmall),
            ),
          const SizedBox(height: StudioSpacing.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: onOpenGuide,
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(actionLabel),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingDestinationNoteBox extends StatelessWidget {
  final String title;
  final String message;

  const _PendingDestinationNoteBox({
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: StudioSpacing.md,
        vertical: StudioSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            size: StudioIconSize.md,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: StudioSpacing.xxs),
                Text(message, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DestinationPreviewBox extends StatelessWidget {
  final String label;
  final String value;

  const _DestinationPreviewBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: StudioSpacing.md,
        vertical: StudioSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: StudioRadius.medium,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(
            Icons.public_outlined,
            size: StudioIconSize.md,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: StudioSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.labelMedium),
                const SizedBox(height: StudioSpacing.xxs),
                SelectableText(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
