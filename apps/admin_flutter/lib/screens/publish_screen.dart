import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/studio_theme.dart';
import '../services/api_client.dart';
import '../services/arvan_cloud_publisher.dart';
import '../services/ftp_publisher.dart';
import '../services/github_pages_publisher.dart';
import '../state/publishing_controller.dart';
import '../state/studio_controller.dart';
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
  final TextEditingController _ghTokenController = TextEditingController();
  final TextEditingController _ghRepoController = TextEditingController();
  final TextEditingController _ghBranchController = TextEditingController(
    text: 'gh-pages',
  );
  bool _ghShowOptions = false;
  bool _ghObscureToken = true;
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
  }

  void _hydrateHostFields() {
    final c = widget.controller;
    final defaultSlug = c.derivedCloudflareProjectName;

    if (!_cfAuthChoiceInitialized) {
      _cfUseTokenAuth = !c.cloudflareOAuthConfigured;
      _cfAuthChoiceInitialized = true;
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
    _ghTokenController.dispose();
    _ghRepoController.dispose();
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

  Future<void> _submitCallback() async {
    final value = _callbackController.text.trim();
    if (value.isEmpty) {
      widget.controller.showMessage(
        'لینک صفحهٔ بازگشت Cloudflare را وارد کنید.',
        isError: true,
      );
      return;
    }
    await widget.controller.completeCloudflareCallback(value);
    if (mounted && widget.controller.cloudflareStatus?.authenticated == true) {
      _callbackController.clear();
    }
  }

  Future<void> _submitCloudflareTokenConnect() async {
    final token = _cfTokenController.text.trim();
    if (token.isEmpty) {
      widget.controller.showMessage(
        'لطفاً توکن API کلودفلر را وارد کنید.',
        isError: true,
      );
      return;
    }
    await widget.controller.connectCloudflareWithToken(token);
    if (mounted && widget.controller.cloudflareStatus?.authenticated == true) {
      _cfTokenController.clear();
    }
  }

  Future<void> _submitGitHubConnect() async {
    final token = _ghTokenController.text.trim();
    if (token.isEmpty) {
      widget.controller.showMessage(
        'لطفاً توکن دسترسی GitHub را وارد کنید.',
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
    }
  }

  Future<void> _submitArvanConnect() async {
    final ak = _arvanAccessController.text.trim();
    final sk = _arvanSecretController.text.trim();
    if (ak.isEmpty || sk.isEmpty) {
      widget.controller.showMessage(
        'Access Key و Secret Key ابر آروان الزامی هستند.',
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

  Future<void> _submitFtpConnect() async {
    final creds = _buildFtpCredentials(requirePassword: true);
    if (creds == null) {
      widget.controller.showMessage(
        'آدرس سرور، نام کاربری و رمز عبور FTP الزامی هستند.',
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
        _hydrateHostFields();
        final selectedId = controller.selectedPublishProviderId;
        final providers = controller.publishProviders;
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
            const StudioPageHeader(
              title: 'ساخت و انتشار',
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
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: ghUrl,
                hasPublishedUrl: ghUrl != null,
              ),
              'arvan-cloud' => _buildArvanCard(
                context: context,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: arvanUrl,
                hasPublishedUrl: arvanUrl != null,
              ),
              'ftp' => _buildFtpCard(
                context: context,
                controller: controller,
                progress: progress,
                error: error,
                lastResult: lastResult,
                url: ftpUrl,
                hasPublishedUrl: ftpUrl != null,
              ),
              _ => _buildCloudflareCard(
                context: context,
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
    final authBadgeText = status?.authMode == 'api_token'
        ? 'توکن API'
        : 'OAuth';

    return StudioSectionCard(
      title: 'Cloudflare Pages',
      subtitle: connected && accountName != null && accountName.isNotEmpty
          ? 'حساب فعال: $accountName ($authBadgeText)'
          : 'انتشار مستقیم خروجی استاتیک روی Cloudflare Pages',
      icon: Icons.cloud_outlined,
      trailing: StudioStatusBadge(
        label: connected ? 'متصل' : 'متصل نیست',
        tone: connected ? StudioTone.success : StudioTone.neutral,
        icon: connected
            ? Icons.cloud_done_outlined
            : Icons.cloud_off_outlined,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ..._buildSharedAlerts(progress: progress, error: error),
          if (!connected &&
              (_cfShowOptions || !controller.cloudflareOAuthConfigured)) ...[
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.xs,
              children: [
                if (controller.cloudflareOAuthConfigured)
                  ChoiceChip(
                    label: const Text('ورود سریع (OAuth)'),
                    selected: !_cfUseTokenAuth,
                    onSelected: controller.busy
                        ? null
                        : (_) => setState(() => _cfUseTokenAuth = false),
                  ),
                ChoiceChip(
                  label: const Text('اتصال با توکن API (مستقل از دامنه)'),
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
                  labelText: 'توکن API کلودفلر',
                  hintText: 'توکن ساخته‌شده در Cloudflare Dashboard',
                  suffixIcon: IconButton(
                    tooltip: _cfObscureToken ? 'نمایش' : 'مخفی',
                    icon: Icon(
                      _cfObscureToken
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    onPressed: () =>
                        setState(() => _cfObscureToken = !_cfObscureToken),
                  ),
                ),
                onSubmitted: (_) => _submitCloudflareTokenConnect(),
              ),
              const SizedBox(height: StudioSpacing.sm),
              _TokenGuideBox(
                title: 'راهنمای ساخت توکن Cloudflare (مستقل از دامنه)',
                steps: const [
                  '۱. در صفحهٔ API Tokens روی «Create Token» و سپس «Create Custom Token» بزنید.',
                  '۲. در بخش Permissions دو دسترسی اضافه کنید: Account → Cloudflare Pages → Edit و Account → Account Settings → Read.',
                  '۳. توکن ساخته شده را کپی کرده و در کادر بالا وارد کنید.',
                ],
                actionLabel: 'ساخت توکن در Cloudflare',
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
              decoration: const InputDecoration(
                labelText: 'حساب Cloudflare',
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
              decoration: const InputDecoration(
                labelText: 'نام پروژه Cloudflare Pages',
                hintText: 'my-site (حروف کوچک انگلیسی، عدد و خط تیره)',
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
              label: 'نشانی زنده سایت در Cloudflare Pages',
              value: url.toString(),
            )
          else if (sanitizedProject.isNotEmpty)
            _PendingDestinationNoteBox(
              title: 'پروژه آمادهٔ ساخت: $sanitizedProject',
              message:
                  'در اولین انتشار، پروژه روی Cloudflare ساخته می‌شود و نشانی نهایی سایت پس از اولین انتشار در همین بخش ارائه خواهد شد.',
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!connected && !_cfUseTokenAuth)
                FilledButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.connectCloudflare,
                  icon: const Icon(Icons.cloud_outlined),
                  label: const Text('Connect Cloudflare'),
                ),
              if (!connected && _cfUseTokenAuth)
                FilledButton.icon(
                  onPressed: controller.busy
                      ? null
                      : _submitCloudflareTokenConnect,
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: const Text('اتصال با توکن Cloudflare'),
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
                  label: const Text('انتشار در Cloudflare'),
                ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: const Text('خروجی ZIP سایت'),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.disconnectCloudflare,
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('قطع اتصال'),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('باز کردن سایت منتشرشده'),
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
                  _cfShowOptions ? 'بستن گزینه‌ها' : 'گزینه‌های پیشرفته',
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
                    'تکمیل دستی بازگشت OAuth',
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: StudioSpacing.xs),
                  Text(
                    'اگر مجوز Cloudflare را در مرورگر تأیید کرده‌اید اما صفحه به‌صورت خودکار به استودیو برنگشت، نشانی صفحهٔ بازگشت (/oauth/callback?...) را اینجا وارد کنید:',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  TextField(
                    controller: _callbackController,
                    enabled: !controller.busy,
                    decoration: const InputDecoration(
                      labelText: 'نشانی بازگشت OAuth',
                      hintText: 'https://.../oauth/callback?code=...&state=...',
                    ),
                    onSubmitted: (_) => _submitCallback(),
                  ),
                  const SizedBox(height: StudioSpacing.sm),
                  Wrap(
                    spacing: StudioSpacing.sm,
                    runSpacing: StudioSpacing.sm,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: controller.busy ? null : _submitCallback,
                        icon: const Icon(Icons.check_rounded),
                        label: const Text('تکمیل اتصال'),
                      ),
                      TextButton(
                        onPressed: controller.busy
                            ? null
                            : () {
                                _callbackController.clear();
                                controller.cancelPendingCloudflareAuth();
                              },
                        child: const Text('انصراف'),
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
    required StudioController controller,
    required String? progress,
    required String? error,
    required CloudflarePublishResult? lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final status = controller.gitHubStatus;
    final connected = status?.connected == true;
    final owner = status?.username ?? '';
    final repoInput = _ghRepoController.text.trim().isNotEmpty
        ? _ghRepoController.text.trim()
        : (status?.repoName ?? controller.derivedCloudflareProjectName);
    final normalizedRepo = GitHubPagesPublisher.normalizeRepoName(
      repoInput,
      username: owner.isNotEmpty ? owner : null,
    );
    final branch = _ghBranchController.text.trim().isNotEmpty
        ? _ghBranchController.text.trim()
        : 'gh-pages';

    return StudioSectionCard(
      title: 'GitHub Pages',
      subtitle: connected && owner.isNotEmpty
          ? 'حساب متصل: $owner'
          : 'ساخت خودکار مخزن و انتشار افزایشی فایل‌های تغییریافته روی GitHub Pages',
      icon: Icons.code_rounded,
      trailing: StudioStatusBadge(
        label: connected ? 'متصل' : 'متصل نیست',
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
            TextField(
              controller: _ghTokenController,
              enabled: !controller.busy,
              obscureText: _ghObscureToken,
              decoration: InputDecoration(
                labelText: 'توکن دسترسی GitHub (Personal Access Token)',
                hintText: 'ghp_... یا github_pat_...',
                suffixIcon: IconButton(
                  tooltip: _ghObscureToken ? 'نمایش' : 'مخفی',
                  icon: Icon(
                    _ghObscureToken
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () =>
                      setState(() => _ghObscureToken = !_ghObscureToken),
                ),
              ),
              onSubmitted: (_) => _submitGitHubConnect(),
            ),
            const SizedBox(height: StudioSpacing.sm),
            _TokenGuideBox(
              title: 'راهنمای ساخت توکن GitHub',
              steps: const [
                '۱. روی دکمهٔ پایین بزنید تا فرم ساخت توکن با دسترسی «repo» آماده باز شود.',
                '۲. در صفحهٔ GitHub روی «Generate token» کلیک کنید و مقدار ساخته‌شده را کپی نمایید.',
                '۳. توکن را در کادر بالا وارد کنید (برای ساخت مخزن و فعال‌سازی خودکار Pages کافی است).',
              ],
              actionLabel: 'ساخت توکن در GitHub با دسترسی repo',
              onOpenGuide: () => launchUrl(
                Uri.parse(
                  'https://github.com/settings/tokens/new?description=Asan%20Studio&scopes=repo',
                ),
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          TextButton(
            onPressed: controller.busy
                ? null
                : () => setState(() => _ghShowOptions = !_ghShowOptions),
            child: Text(_ghShowOptions ? 'بستن گزینه‌ها' : 'گزینه‌های پیشرفته'),
          ),
          if (_ghShowOptions) ...[
            TextField(
              controller: _ghRepoController,
              enabled: !controller.busy,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'نام مخزن GitHub',
                hintText: 'my-site یا username.github.io',
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
            TextField(
              controller: _ghBranchController,
              enabled: !controller.busy,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'شاخه انتشار (Branch)',
                hintText: 'gh-pages',
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          if (hasPublishedUrl && url != null)
            _DestinationPreviewBox(
              label: 'نشانی زنده سایت در GitHub Pages',
              value: url.toString(),
            )
          else
            _PendingDestinationNoteBox(
              title: owner.isNotEmpty
                  ? 'مخزن آمادهٔ ساخت: $owner/$normalizedRepo (شاخه: $branch)'
                  : 'مخزن آمادهٔ ساخت: $normalizedRepo (شاخه: $branch)',
              message:
                  'در اولین انتشار، مخزن و GitHub Pages به‌صورت خودکار ساخته و فعال می‌شوند و نشانی نهایی پس از اولین انتشار ارائه می‌گردد.',
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              if (!connected)
                FilledButton.icon(
                  onPressed: controller.busy ? null : _submitGitHubConnect,
                  icon: const Icon(Icons.login_rounded),
                  label: const Text('اتصال به GitHub'),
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
                  label: const Text('انتشار در GitHub Pages'),
                ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: const Text('خروجی ZIP سایت'),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.disconnectGitHub,
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('قطع اتصال'),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('باز کردن سایت منتشرشده'),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'github-pages')
            _buildResultSection(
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
      title: 'ابر آروان',
      subtitle: connected && (status?.accessKeyPreview?.isNotEmpty ?? false)
          ? 'کلید متصل: ${status!.accessKeyPreview}'
          : 'انتشار افزایشی فایل‌ها در فضای ابری آروان با فعال‌سازی خودکار وب‌سایت ایستا',
      icon: Icons.cloud_queue_rounded,
      trailing: StudioStatusBadge(
        label: connected ? 'متصل' : 'متصل نیست',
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
              decoration: const InputDecoration(
                labelText: 'Access Key ابر آروان',
              ),
            ),
            const SizedBox(height: StudioSpacing.md),
            TextField(
              controller: _arvanSecretController,
              enabled: !controller.busy,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Secret Key ابر آروان',
              ),
            ),
            const SizedBox(height: StudioSpacing.sm),
            _TokenGuideBox(
              title: 'راهنمای دریافت کلیدهای ابر آروان',
              steps: const [
                '۱. وارد پنل کاربری ابر آروان (بخش فضای ابری / Object Storage) شوید.',
                '۲. از بخش کلیدهای دسترسی، Access Key و Secret Key بسازید و در بالا وارد کنید.',
              ],
              actionLabel: 'ورود به پنل ابر آروان',
              onOpenGuide: () =>
                  launchUrl(Uri.parse('https://panel.arvancloud.ir/')),
            ),
            const SizedBox(height: StudioSpacing.md),
          ],
          DropdownButtonFormField<String>(
            initialValue: _arvanCustomRegion ? 'custom' : _arvanRegion,
            decoration: const InputDecoration(labelText: 'منطقه ابری (Region)'),
            items: [
              for (final preset in ArvanCloudPublisher.presets)
                DropdownMenuItem(
                  value: preset.region,
                  child: Text(preset.label),
                ),
              const DropdownMenuItem(
                value: 'custom',
                child: Text('نشانی Endpoint سفارشی'),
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
              decoration: const InputDecoration(
                labelText: 'دامنه Endpoint ابر آروان',
                hintText: 's3.ir-thr-at1.arvanstorage.ir',
              ),
            ),
          ],
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _arvanBucketController,
            enabled: !controller.busy,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'نام باکت (Bucket)',
              hintText: 'my-site-bucket',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          if (hasPublishedUrl && url != null)
            _DestinationPreviewBox(
              label: 'نشانی زنده سایت در ابر آروان',
              value: url.toString(),
            )
          else
            _PendingDestinationNoteBox(
              title: 'باکت آمادهٔ ساخت: $bucket ($endpoint)',
              message:
                  'در اولین انتشار، باکت و میزبانی وب ایستا به‌صورت خودکار ساخته می‌شوند و نشانی نهایی سایت پس از اولین انتشار ارائه می‌گردد.',
            ),
          const SizedBox(height: StudioSpacing.md),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              if (!connected)
                FilledButton.icon(
                  onPressed: controller.busy ? null : _submitArvanConnect,
                  icon: const Icon(Icons.vpn_key_outlined),
                  label: const Text('اتصال به ابر آروان'),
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
                label: const Text('انتشار در ابر آروان'),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: const Text('خروجی ZIP سایت'),
              ),
              if (connected)
                TextButton.icon(
                  onPressed: controller.busy
                      ? null
                      : controller.disconnectArvan,
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('قطع اتصال'),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('باز کردن سایت منتشرشده'),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'arvan-cloud')
            _buildResultSection(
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
      title: 'FTP / FTPS',
      subtitle: configured
          ? 'سرور فعال: ${status!.host}:${status.port} (${status.remotePath})'
          : 'همگام‌سازی مستقیم و افزایشی با هاست اشتراکی یا سرور اختصاصی',
      icon: Icons.storage_rounded,
      trailing: StudioStatusBadge(
        label: configured ? 'پیکربندی شده' : 'تنظیم نشده',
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
                  decoration: const InputDecoration(
                    labelText: 'نشانی سرور FTP',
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
                  decoration: const InputDecoration(
                    labelText: 'پورت',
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
            decoration: const InputDecoration(
              labelText: 'نام کاربری FTP',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpPassController,
            enabled: !controller.busy,
            obscureText: true,
            decoration: InputDecoration(
              labelText: configured
                  ? 'رمز عبور FTP (در صورت تغییر وارد کنید)'
                  : 'رمز عبور FTP',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpPathController,
            enabled: !controller.busy,
            decoration: const InputDecoration(
              labelText: 'مسیر پوشه روی سرور',
              hintText: '/public_html',
            ),
          ),
          const SizedBox(height: StudioSpacing.md),
          TextField(
            controller: _ftpUrlController,
            enabled: !controller.busy,
            decoration: const InputDecoration(
              labelText: 'نشانی عمومی سایت (اختیاری)',
              hintText: 'https://example.com',
            ),
          ),
          const SizedBox(height: StudioSpacing.xs),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('استفاده از اتصال امن FTPS (TLS)'),
            value: _ftpUseFtps,
            onChanged: controller.busy
                ? null
                : (v) => setState(() => _ftpUseFtps = v),
          ),
          if (hasPublishedUrl && url != null) ...[
            const SizedBox(height: StudioSpacing.sm),
            _DestinationPreviewBox(
              label: 'نشانی سایت منتشرشده روی FTP',
              value: url.toString(),
            ),
          ],
          const SizedBox(height: StudioSpacing.sm),
          Wrap(
            spacing: StudioSpacing.sm,
            runSpacing: StudioSpacing.sm,
            children: [
              FilledButton.tonalIcon(
                onPressed: controller.busy ? null : _submitFtpConnect,
                icon: const Icon(Icons.verified_user_outlined),
                label: const Text('بررسی و ذخیره اتصال'),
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
                label: const Text('انتشار روی FTP'),
              ),
              OutlinedButton.icon(
                onPressed: controller.busy || controller.content == null
                    ? null
                    : controller.downloadStaticZip,
                icon: const Icon(Icons.folder_zip_outlined),
                label: const Text('خروجی ZIP سایت'),
              ),
              if (configured)
                TextButton.icon(
                  onPressed: controller.busy ? null : controller.disconnectFtp,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('پاک کردن اطلاعات FTP'),
                ),
              if (hasPublishedUrl && url != null)
                TextButton.icon(
                  onPressed: () => launchUrl(url),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('باز کردن سایت منتشرشده'),
                ),
            ],
          ),
          if (lastResult != null && lastResult.providerId == 'ftp')
            _buildResultSection(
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
    required CloudflarePublishResult lastResult,
    required Uri? url,
    required bool hasPublishedUrl,
  }) {
    final statsParts = <String>[];
    if (lastResult.totalFiles != null) {
      statsParts.add('کل فایل‌ها: ${lastResult.totalFiles}');
    }
    if (lastResult.uploadedFiles != null) {
      statsParts.add('آپلودشده: ${lastResult.uploadedFiles}');
    }
    if (lastResult.unchangedFiles != null) {
      statsParts.add('بدون تغییر: ${lastResult.unchangedFiles}');
    }
    if (lastResult.deletedFiles != null && lastResult.deletedFiles! > 0) {
      statsParts.add('حذف‌شده: ${lastResult.deletedFiles}');
    }

    final baseMessage =
        lastResult.message ?? 'انتشار سایت با موفقیت انجام شد.';
    final fullMessage = statsParts.isEmpty
        ? baseMessage
        : '$baseMessage\n${statsParts.join(' • ')}';

    return Padding(
      padding: const EdgeInsets.only(top: StudioSpacing.lg),
      child: StudioAlertBanner(
        tone: lastResult.verified ? StudioTone.success : StudioTone.info,
        title: lastResult.projectName != null
            ? 'مقصد: ${lastResult.projectName}'
            : 'نتیجهٔ انتشار',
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
