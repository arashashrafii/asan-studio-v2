import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/i18n/studio_localizations.dart';
import '../core/theme/design_tokens.dart';
import '../services/github_oauth_service.dart';
import '../services/github_pages_publisher.dart';
import '../state/studio_controller.dart';
import 'github_connection_controls.dart';
import 'github_device_authorization_dialog.dart';
import 'github_request_error_message.dart';
import 'studio_ui.dart';

/// Shared configuration of a "pick or create" [GitHubSourceSelector].
///
/// Setup (theme import) and Settings → GitHub backup use the same widget with
/// different presets. Setup can select public or private repositories and
/// starts with repository creation visible. Backup lists private writable
/// repositories first and reveals private repository creation on demand.
///
/// Screen-specific widget keys, callbacks and the persisted-selection policy
/// stay with the caller: this class only describes the form.
@immutable
class GitHubSourceSelectorConfig {
  const GitHubSourceSelectorConfig({
    this.showCreateForm = true,
    this.allowCreateFormToggle = false,
    this.createPrivateByDefault = true,
    this.autoSelectFirst = false,
    this.privateOnly = false,
    this.requirePushAccess = false,
    this.hintKey,
    this.emptyStateKey,
    this.signInHintKey,
    this.signInUnavailableKey,
  });

  /// Show the inline "create new source" form (name field, create button and
  /// the private/public toggle).
  final bool showCreateForm;

  /// Let the user reveal a hidden create form after first choosing from the
  /// existing repository list.
  final bool allowCreateFormToggle;

  /// Initial state of the create form's private toggle. The user can always
  /// switch it unless [privateOnly] is set.
  final bool createPrivateByDefault;

  /// Select the first eligible repository automatically when nothing is
  /// selected. Kept off for theme import and backup: an automatic pick would
  /// enable a destructive action without the user choosing anything.
  final bool autoSelectFirst;

  /// Restrict the dropdown to private repositories.
  final bool privateOnly;

  /// Additionally require push permission.
  final bool requirePushAccess;

  /// Localization key of the explanatory text under the dropdown, resolved by
  /// the widget with the active locale.
  final String? hintKey;

  /// Localization key of the empty state shown when the account has no
  /// eligible repository, resolved by the widget with the active locale.
  final String? emptyStateKey;
  final String? signInHintKey;
  final String? signInUnavailableKey;

  /// Setup → "Import theme from GitHub": pick one of the account's
  /// repositories (private or public) or create a new one.
  static const GitHubSourceSelectorConfig themeSource =
      GitHubSourceSelectorConfig(
        hintKey: 'setup.githubSourceSubtitle',
        emptyStateKey: 'githubSource.empty',
      );

  static const themeImport = GitHubSourceSelectorConfig(
    signInHintKey: 'themeImport.privateGitHubHint',
    signInUnavailableKey: 'themeImport.signInUnavailableHint',
  );

  /// Settings → GitHub backup destination: the same form, but a pick is only
  /// persisted when it is private and writable. The caller verifies again.
  static const GitHubSourceSelectorConfig backupDestination =
      GitHubSourceSelectorConfig(
        showCreateForm: false,
        allowCreateFormToggle: true,
        privateOnly: true,
        requirePushAccess: true,
        hintKey: 'github.backupDestinationHint',
        emptyStateKey: 'githubSource.backupEmpty',
      );
}

/// Shared GitHub connection and repository form for Setup, Publish, theme
/// import, Settings backup, and sync.
///
/// Lists every repository of the connected account in one dropdown (with a
/// private/public badge, `owner/name` and the default branch), offers a
/// refresh action and an inline "create new source" form. The widget owns no
/// persistence: callers react to [onRepoChanged] and decide whether to store
/// the choice (publish target, backup destination, theme import).
class GitHubSourceSelector extends StatefulWidget {
  final StudioController controller;
  final bool busy;

  /// Currently selected repository (`owner/name`). A saved choice is not
  /// itself proof of repository access.
  final String? selectedRepo;

  /// Called whenever the effective selection changes: user pick, automatic
  /// first-repo selection, or a repository created by the inline form.
  final ValueChanged<String>? onRepoChanged;

  /// Called with the loaded repository list (including after create), so a
  /// caller can resolve the default branch of the selection.
  final ValueChanged<List<GitHubRepoSummary>>? onReposLoaded;

  /// Shared form preset (Setup theme import, Settings backup). When set it
  /// supplies [privateOnly], [requirePushAccess], [createPrivateByDefault],
  /// [showCreateForm], [autoSelectFirst] and the localized hint/empty state
  /// from [GitHubSourceSelectorConfig.hintKey] /
  /// [GitHubSourceSelectorConfig.emptyStateKey]. Explicitly passed values win
  /// over the preset.
  final GitHubSourceSelectorConfig? config;

  /// Restrict the dropdown to private repositories (Settings backup).
  final bool? privateOnly;

  /// Additionally require push permission (Settings backup).
  final bool? requirePushAccess;

  /// Default state of the create form's private toggle. Forced to private
  /// when [privateOnly] is set.
  final bool? createPrivateByDefault;

  /// Pre-filled repository name for the create form (usually the site slug).
  final String? defaultNewRepoName;

  /// Optional heading rendered above the dropdown.
  final String? title;

  /// Optional explanation rendered under the dropdown.
  final String? hintText;

  /// Hide the inline create form (e.g. read-only contexts).
  final bool? showCreateForm;

  /// Select the first eligible repository automatically when nothing is
  /// selected yet. Disable where an empty selection is meaningful or where a
  /// selection would trigger a destructive action (backup, theme import).
  final bool? autoSelectFirst;

  /// Repository the installed theme was imported from (`owner/name`).
  /// Legacy Publish targets may also reference an unlisted theme source.
  final String? themeSourceRepo;

  /// Replaces the default "no repositories" text, so callers can show an
  /// actionable empty state (e.g. the backup dialog).
  final String? emptyStateText;

  /// Bump to discard an uncommitted dropdown pick and fall back to
  /// [selectedRepo] (e.g. after a backup destination was rejected).
  final int selectionRevision;

  /// Called right after the inline form created a repository, before
  /// [onRepoChanged]. Lets callers distinguish "created" from "picked".
  final ValueChanged<GitHubRepoSummary>? onRepoCreated;

  // Key overrides keep existing widget-test keys stable while the same
  // widget is reused in several places.
  final Key? dropdownKey;
  final Key? refreshKey;
  final Key? nameFieldKey;
  final Key? createButtonKey;
  final Key? privateToggleKey;

  /// Root key of the whole selector (defaults to
  /// `github_source_selector`).
  final Key? widgetKey;

  const GitHubSourceSelector({
    super.key,
    required this.controller,
    this.busy = false,
    this.selectedRepo,
    this.onRepoChanged,
    this.onReposLoaded,
    this.config,
    this.privateOnly,
    this.requirePushAccess,
    this.createPrivateByDefault,
    this.defaultNewRepoName,
    this.title,
    this.hintText,
    this.showCreateForm,
    this.autoSelectFirst,
    this.themeSourceRepo,
    this.emptyStateText,
    this.selectionRevision = 0,
    this.onRepoCreated,
    this.dropdownKey,
    this.refreshKey,
    this.nameFieldKey,
    this.createButtonKey,
    this.privateToggleKey,
    this.widgetKey,
  });

  @override
  State<GitHubSourceSelector> createState() => _GitHubSourceSelectorState();
}

class _GitHubSourceSelectorState extends State<GitHubSourceSelector>
    with WidgetsBindingObserver {
  final _newRepoController = TextEditingController();
  String _repoQuery = '';

  List<GitHubRepoSummary> _repos = const [];
  String _selected = '';
  String _lastReported = '';
  String? _error;
  String? _success;
  bool _loading = false;
  bool _creating = false;
  bool _createPrivate = false;
  String? _loadedAccount;
  int _accountRevision = 0;
  bool _autoSelectionDone = false;
  bool _createFormExpanded = false;

  final _callbackController = TextEditingController();
  StreamSubscription<String>? _callbackSub;

  bool get _busy => widget.busy || controller.busy;

  StudioController get controller => widget.controller;

  String? get _connectedAccount => controller.isGitHubConnected
      ? controller.gitHubStatus?.username ?? ''
      : null;

  GitHubSourceSelectorConfig? get _config => widget.config;

  bool get _privateOnly => widget.privateOnly ?? _config?.privateOnly ?? false;

  bool get _requirePushAccess =>
      widget.requirePushAccess ?? _config?.requirePushAccess ?? false;

  bool get _createPrivateByDefault =>
      widget.createPrivateByDefault ?? _config?.createPrivateByDefault ?? false;

  bool get _showCreateForm =>
      (widget.showCreateForm ?? _config?.showCreateForm ?? true) ||
      _createFormExpanded;

  bool get _allowCreateFormToggle => _config?.allowCreateFormToggle ?? false;

  bool get _autoSelectFirst =>
      widget.autoSelectFirst ?? _config?.autoSelectFirst ?? true;

  Key get _dropdownKey =>
      widget.dropdownKey ?? const ValueKey('github_source_dropdown');
  Key get _refreshKey =>
      widget.refreshKey ?? const ValueKey('github_source_refresh_btn');
  Key get _nameFieldKey =>
      widget.nameFieldKey ?? const ValueKey('github_source_name_input');
  Key get _createButtonKey =>
      widget.createButtonKey ?? const ValueKey('github_source_create_btn');
  Key get _privateToggleKey =>
      widget.privateToggleKey ?? const ValueKey('github_source_private_toggle');

  @override
  void initState() {
    super.initState();
    _selected = widget.selectedRepo?.trim() ?? '';
    _createPrivate = _privateOnly || _createPrivateByDefault;
    final seed = widget.defaultNewRepoName?.trim() ?? '';
    if (seed.isNotEmpty) _newRepoController.text = seed;
    _loadedAccount = _connectedAccount;
    WidgetsBinding.instance.addObserver(this);
    controller.addListener(_onControllerChanged);
    _callbackSub = controller.gitHubIncomingCallbacks.listen((url) {
      if (mounted && !_busy && !controller.isGitHubConnected) {
        unawaited(_completeCallback(url));
      }
    });
    if (_loadedAccount == null && controller.gitHubOAuthStatus == null) {
      unawaited(controller.loadGitHubState());
    }
    if (_loadedAccount != null) {
      unawaited(_loadRepos());
    }
  }

  @override
  void didUpdateWidget(covariant GitHubSourceSelector oldWidget) {
    super.didUpdateWidget(oldWidget);
    // No setState here: this runs during the parent's build, and the widgets
    // below are rebuilt with the updated fields anyway.
    final desired = widget.selectedRepo?.trim() ?? '';
    if (widget.selectionRevision != oldWidget.selectionRevision) {
      // The caller rejected the last pick: drop it, including when the
      // persisted selection is empty.
      _selected = desired;
      _lastReported = desired;
    } else if (desired != (oldWidget.selectedRepo?.trim() ?? '')) {
      _selected = desired;
      _lastReported = desired;
    }
    if (_privateOnly && !_createPrivate) {
      _createPrivate = true;
    }
    if (_newRepoController.text.trim().isEmpty) {
      final seed = widget.defaultNewRepoName?.trim() ?? '';
      if (seed.isNotEmpty) _newRepoController.text = seed;
    }
  }

  void _onControllerChanged() {
    final account = _connectedAccount;
    final changed = account != _loadedAccount;
    setState(() {
      if (changed) {
        _loadedAccount = account;
        _accountRevision++;
        _repoQuery = '';
        _selected = '';
        _autoSelectionDone = false;
        _creating = false;
        _repos = const [];
        _loading = false;
        _error = null;
        _success = null;
        _lastReported = '';
      }
    });
    if (changed && account != null) unawaited(_loadRepos());
  }

  Future<void> _signIn() async {
    final account = _connectedAccount;
    await runGitHubDeviceSignIn(
      context,
      cancel: controller.publishing.cancelPendingGitHubAuth,
      connect: (prompt) =>
          controller.connectGitHubWithOAuth(onDeviceAuthorization: prompt),
    );
    if (!mounted || account == null) return;
    if (controller.publishRetryAction == 'connect_github_oauth') {
      setState(() => _error = _friendlyError(controller.publishError ?? ''));
    } else if (account == _connectedAccount) {
      await _loadRepos();
    }
  }

  Future<void> _completeCallback(String value) async {
    final raw = value.trim();
    if (raw.isEmpty) return;
    await controller.completeGitHubCallback(raw);
    if (mounted && controller.isGitHubConnected) _callbackController.clear();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        controller.isGitHubConnected &&
        !_busy &&
        !_loading) {
      unawaited(_loadRepos());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    controller.removeListener(_onControllerChanged);
    _callbackSub?.cancel();
    _callbackController.dispose();
    _newRepoController.dispose();
    super.dispose();
  }

  bool _matchesFilters(GitHubRepoSummary repo) {
    if (_privateOnly && !repo.isPrivate) return false;
    if (_requirePushAccess && !repo.canPush) return false;
    return true;
  }

  List<GitHubRepoSummary> get _eligibleRepos =>
      _repos.where(_matchesFilters).toList();

  Future<void> _loadRepos() async {
    if (!controller.isGitHubConnected || _loading) return;
    final accountRevision = _accountRevision;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await controller.listGitHubRepositories();
      if (!mounted || accountRevision != _accountRevision) return;
      setState(() {
        _repos = list;
        if (_eligibleRepos.length < 2) _repoQuery = '';
        _loading = false;
        _error = null;
      });
      widget.onReposLoaded?.call(list);
      _resolveSelection();
    } catch (e) {
      if (!mounted || accountRevision != _accountRevision) return;
      setState(() {
        _loading = false;
        _error = e is TypeError
            ? context.l10n.t('github.repositoryInvalidResponse')
            : githubRequestErrorMessage(context.l10n, e) ??
                  _friendlyError(e.toString());
      });
    }
  }

  /// Picks a sensible default once the list is known: keep an existing
  /// selection, otherwise select the first eligible repository (never for
  /// the backup destination, where an empty choice means "not configured").
  void _resolveSelection() {
    final eligible = _eligibleRepos;
    final current = _selected.trim();
    if (current.isNotEmpty) {
      final match = eligible
          .where((r) => r.fullName.toLowerCase() == current.toLowerCase())
          .firstOrNull;
      if (match != null && match.fullName != _selected) {
        setState(() => _selected = match.fullName);
      }
      return;
    }
    if (_autoSelectionDone ||
        !_autoSelectFirst ||
        _privateOnly ||
        eligible.isEmpty) {
      return;
    }
    _autoSelectionDone = true;
    final first = eligible.first.fullName;
    setState(() => _selected = first);
    _lastReported = first;
    widget.onRepoChanged?.call(first);
  }

  void _select(String? fullName) {
    final value = (fullName ?? '').trim();
    if (value == _lastReported) return;
    if (value.isEmpty || value == _selected) return;
    setState(() {
      _selected = value;
      _error = null;
      _success = null;
    });
    _lastReported = value;
    widget.onRepoChanged?.call(value);
  }

  Future<void> _createRepository() async {
    final rawName = _newRepoController.text.trim();
    if (rawName.isEmpty || _creating) return;
    final revision = _accountRevision;
    final l10n = context.l10n;
    setState(() {
      _creating = true;
      _error = null;
      _success = null;
    });
    try {
      final created = await controller.createGitHubRepository(
        repoName: rawName,
        isPrivate: _createPrivate,
      );
      if (!mounted || revision != _accountRevision) return;
      if (created == null) {
        throw Exception(
          controller.publishError ?? l10n.t('githubSource.createFailed'),
        );
      }
      setState(() {
        _creating = false;
        _selected = created.fullName;
        _repos = [
          created,
          ..._repos.where((r) => r.fullName != created.fullName),
        ];
        _success = l10n.tf('github.repoCreatedMsg', {'repo': created.fullName});
      });
      widget.onReposLoaded?.call(_repos);
      widget.onRepoCreated?.call(created);
      _lastReported = created.fullName;
      widget.onRepoChanged?.call(created.fullName);
    } catch (e) {
      if (!mounted || revision != _accountRevision) return;
      setState(() {
        _creating = false;
        _error = _friendlyError(e.toString());
      });
    }
  }

  Future<void> _openAccess(String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {
      // A device may have no browser registered. Offer a copyable link.
    }
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.t('github.openVerificationPage')),
        content: SelectableText(url, textDirection: TextDirection.ltr),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.t('app.close')),
          ),
        ],
      ),
    );
  }

  String _friendlyError(String raw) {
    // A post-token /user request can enter via controller.publishError.
    if (raw == 'GitHub name lookup failed.' ||
        raw == 'GitHub connection failed.' ||
        raw == 'GitHub request timed out.' ||
        raw == githubSignInNetworkError ||
        raw.contains('ClientException') ||
        raw.contains('SocketException')) {
      return context.l10n.t('github.signInNetworkError');
    }
    var text = raw.trim();
    while (text.startsWith('Exception:')) {
      text = text.substring('Exception:'.length).trim();
    }
    return text;
  }

  bool _compactLayout(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 540 ||
      MediaQuery.textScalerOf(context).scale(14) > 18;

  Widget _repoRow(
    BuildContext context,
    GitHubRepoSummary repo, {
    bool known = true,
  }) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isPrivate = repo.isPrivate;
    final isThemeSource =
        (widget.themeSourceRepo?.trim().toLowerCase() ?? '') ==
        repo.fullName.toLowerCase();
    final badgeColor = isPrivate
        ? scheme.tertiaryContainer
        : scheme.surfaceContainerHighest;
    final badgeText = isPrivate
        ? scheme.onTertiaryContainer
        : scheme.onSurfaceVariant;
    if (_compactLayout(context)) {
      // The collapsed dropdown can be much narrower than the dialog.
      // Keep the access/source badges identifiable without consuming the
      // entire label width; the selected summary below displays the full
      // repository name and branch.
      return Row(
        children: [
          if (known)
            Tooltip(
              key: ValueKey('github_source_badge_${repo.fullName}'),
              message: isPrivate
                  ? l10n.t('themeImport.privateBadge')
                  : l10n.t('publish.ghPublicBadge'),
              child: Icon(
                isPrivate ? Icons.lock_outline_rounded : Icons.public_rounded,
                size: 14,
                color: badgeText,
              ),
            ),
          if (isThemeSource)
            Tooltip(
              key: const ValueKey('github_source_theme_source_badge'),
              message: l10n.t('githubSource.themeSourceBadge'),
              child: Icon(
                Icons.palette_outlined,
                size: 14,
                color: scheme.onPrimaryContainer,
              ),
            ),
          const SizedBox(width: StudioSpacing.xs),
          Expanded(
            child: Text(
              repo.fullName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
            ),
          ),
        ],
      );
    }
    return Row(
      children: [
        if (known)
          Container(
            key: ValueKey('github_source_badge_${repo.fullName}'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPrivate ? Icons.lock_outline_rounded : Icons.public_rounded,
                  size: 11,
                  color: badgeText,
                ),
                const SizedBox(width: 3),
                Text(
                  isPrivate
                      ? l10n.t('themeImport.privateBadge')
                      : l10n.t('publish.ghPublicBadge'),
                  style: theme.textTheme.labelSmall?.copyWith(color: badgeText),
                ),
              ],
            ),
          ),
        if (isThemeSource) ...[
          if (known) const SizedBox(width: StudioSpacing.xxs),
          Container(
            key: const ValueKey('github_source_theme_source_badge'),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.palette_outlined,
                  size: 11,
                  color: scheme.onPrimaryContainer,
                ),
                const SizedBox(width: 3),
                Text(
                  l10n.t('githubSource.themeSourceBadge'),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(width: StudioSpacing.sm),
        Expanded(
          child: Text(
            repo.fullName,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
          ),
        ),
        if (known) ...[
          const SizedBox(width: StudioSpacing.xs),
          Text(
            repo.defaultBranch,
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hintText =
        widget.hintText ??
        (_config?.hintKey == null ? null : l10n.t(_config!.hintKey!));
    final emptyStateText =
        widget.emptyStateText ??
        (_config?.emptyStateKey == null
            ? null
            : l10n.t(_config!.emptyStateKey!));
    final eligible = _eligibleRepos;
    final selected = _selected.trim();
    final installations = controller.gitHubInstallations;
    final warning = controller.gitHubRepositoryWarning;
    final offerGrant =
        installations.isNotEmpty ||
        warning == 'app_not_installed' ||
        warning == 'app_pending_org_approval';
    final themeSource = widget.themeSourceRepo?.trim() ?? '';
    final allowPublishDefaults =
        themeSource.isNotEmpty &&
        !_privateOnly &&
        !_requirePushAccess &&
        !offerGrant &&
        warning == null &&
        !_loading &&
        _error == null;
    bool listed(String name) =>
        eligible.any((r) => r.fullName.toLowerCase() == name.toLowerCase());
    final itemNames = <String>[
      for (final repo in eligible)
        if (repo.fullName.toLowerCase().contains(_repoQuery)) repo.fullName,
      // Publish can also target a theme source outside the account. Never
      // synthesize choices for filtered destinations or GitHub App grants.
      if (allowPublishDefaults &&
          !listed(themeSource) &&
          themeSource.toLowerCase().contains(_repoQuery))
        themeSource,
      if (allowPublishDefaults &&
          selected.isNotEmpty &&
          !listed(selected) &&
          selected.toLowerCase() != themeSource.toLowerCase() &&
          selected.toLowerCase().contains(_repoQuery))
        selected,
    ];
    final selectedItem = itemNames
        .where((name) => name.toLowerCase() == selected.toLowerCase())
        .firstOrNull;
    final summaryByName = {
      for (final repo in eligible) repo.fullName.toLowerCase(): repo,
    };
    final selectedSummary = summaryByName[selected.toLowerCase()];
    GitHubRepoSummary syntheticSummary(String name) => GitHubRepoSummary(
      fullName: name,
      name: name.split('/').last,
      owner: name.contains('/') ? name.split('/').first : '',
      isPrivate: false,
      defaultBranch: 'main',
    );

    final compact = _compactLayout(context);
    final repositoryNameInput = TextField(
      key: _nameFieldKey,
      controller: _newRepoController,
      enabled: !_busy && !_creating,
      textDirection: TextDirection.ltr,
      decoration: InputDecoration(
        labelText: l10n.t('github.newRepoNameLabel'),
        isDense: true,
      ),
      onSubmitted: (_) => _createRepository(),
    );
    final createRepositoryButton = FilledButton.tonalIcon(
      key: _createButtonKey,
      onPressed: (_busy || _creating) ? null : _createRepository,
      icon: _creating
          ? const SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.add_rounded, size: 18),
      label: Text(l10n.t('github.createRepoBtn')),
    );
    return Column(
      key: widget.widgetKey ?? const ValueKey('github_source_selector'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.title != null) ...[
          Text(widget.title!, style: theme.textTheme.titleSmall),
          const SizedBox(height: StudioSpacing.xs),
        ],
        if (!controller.isGitHubConnected) ...[
          if (controller.publishError case final error?)
            StudioAlertBanner(
              tone: StudioTone.danger,
              message: _friendlyError(error),
              onDismiss: controller.clearPublishError,
            ),
          GitHubSignInEmptyState(
            controller: controller,
            busy: _busy,
            body: _config?.signInHintKey == null
                ? null
                : l10n.t(_config!.signInHintKey!),
            unavailableMessage: _config?.signInUnavailableKey == null
                ? null
                : l10n.t(_config!.signInUnavailableKey!),
            callbackController: _callbackController,
            onSignIn: _signIn,
            onCompleteCallback: () =>
                _completeCallback(_callbackController.text),
            onCancelPending: () {
              _callbackController.clear();
              controller.cancelPendingGitHubAuth();
            },
          ),
        ] else ...[
          GitHubAccountPill(
            username: controller.gitHubStatus?.username ?? '',
            busy: _busy || _loading,
            onSwitchAccount: _signIn,
            onDisconnect: controller.disconnectGitHub,
          ),
          if (offerGrant) ...[
            const SizedBox(height: StudioSpacing.sm),
            Wrap(
              spacing: StudioSpacing.sm,
              runSpacing: StudioSpacing.sm,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('github_grant_access_btn'),
                  onPressed: _busy
                      ? null
                      : () => _openAccess(controller.gitHubAppInstallUrl),
                  icon: const Icon(Icons.lock_open_rounded, size: 18),
                  label: Text(l10n.t('github.grantAccessBtn')),
                ),
                for (final installation in installations)
                  OutlinedButton.icon(
                    key: ValueKey(
                      installation == installations.first
                          ? 'github_manage_access_btn'
                          : 'github_manage_access_btn_${installation.id}',
                    ),
                    onPressed: _busy
                        ? null
                        : () => _openAccess(
                            controller.gitHubAppManageUrl(installation.id),
                          ),
                    icon: Icon(
                      installation.isOrganization
                          ? Icons.business_outlined
                          : Icons.person_outline,
                      size: 18,
                    ),
                    label: Text(
                      [
                        l10n.t('github.manageAccessBtn'),
                        if (installation.accountLogin.isNotEmpty)
                          installation.accountLogin,
                      ].join(' · '),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: StudioSpacing.md),
          if (eligible.length > 1)
            TextField(
              key: ValueKey('github_repo_search_$_accountRevision'),
              decoration: InputDecoration(
                hintText: l10n.t('publish.ghSearchReposHint'),
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) =>
                  setState(() => _repoQuery = value.trim().toLowerCase()),
            ),
          if (_repoQuery.isNotEmpty && itemNames.isEmpty)
            Text(l10n.t('search.noResults')),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: KeyedSubtree(
                  key: _dropdownKey,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(
                      'github_source_dropdown_inner_${widget.selectionRevision}',
                    ),
                    isExpanded: true,
                    initialValue: selectedItem,
                    decoration: InputDecoration(
                      labelText: l10n.t('github.repositoriesLabel'),
                      prefixIcon: const Icon(
                        Icons.bookmarks_outlined,
                        size: 18,
                      ),
                      isDense: true,
                    ),
                    items: [
                      for (final name in itemNames)
                        DropdownMenuItem<String>(
                          value: name,
                          child: _repoRow(
                            context,
                            summaryByName[name.toLowerCase()] ??
                                syntheticSummary(name),
                            known: summaryByName.containsKey(
                              name.toLowerCase(),
                            ),
                          ),
                        ),
                    ],
                    onChanged: _busy ? null : _select,
                  ),
                ),
              ),
              const SizedBox(width: StudioSpacing.xs),
              IconButton(
                key: _refreshKey,
                tooltip: l10n.t('themeImport.refreshRepos'),
                onPressed: (_busy || _loading) ? null : _loadRepos,
                icon: _loading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded, size: 18),
              ),
            ],
          ),
          if (hintText != null) ...[
            const SizedBox(height: StudioSpacing.xs),
            Text(
              hintText,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (controller.gitHubRepositoryWarning != null) ...[
            const SizedBox(height: StudioSpacing.xs),
            StudioAlertBanner(
              tone: StudioTone.warning,
              message: _repositoryWarningText(
                context.l10n,
                controller.gitHubRepositoryWarning!,
              ),
            ),
          ],
          if (selectedSummary != null) ...[
            const SizedBox(height: StudioSpacing.xs),
            Text(
              l10n.tf('githubSource.selectedSummary', {
                'repo': selectedSummary.fullName,
                'branch': selectedSummary.defaultBranch,
              }),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (_loading) ...[
            const SizedBox(height: StudioSpacing.xs),
            const LinearProgressIndicator(minHeight: 2),
          ],
          if (_error != null && _error!.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.sm),
            StudioAlertBanner(
              tone: StudioTone.danger,
              message: _error!,
              onDismiss: () => setState(() => _error = null),
              actions: [
                TextButton(
                  key: const ValueKey('github_source_retry_btn'),
                  onPressed: _loading ? null : _loadRepos,
                  child: Text(l10n.t('app.retry')),
                ),
              ],
            ),
          ],
          if (_success != null && _success!.isNotEmpty) ...[
            const SizedBox(height: StudioSpacing.sm),
            StudioAlertBanner(
              tone: StudioTone.success,
              message: _success!,
              onDismiss: () => setState(() => _success = null),
            ),
          ],
          if (!_loading &&
              _error == null &&
              eligible.isEmpty &&
              controller.isGitHubConnected) ...[
            const SizedBox(height: StudioSpacing.xs),
            Text(
              emptyStateText ??
                  (_privateOnly
                      ? l10n.t('githubSource.noPrivateRepos')
                      : l10n.t('githubSource.empty')),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (_allowCreateFormToggle && !_showCreateForm) ...[
            const SizedBox(height: StudioSpacing.sm),
            OutlinedButton.icon(
              key: const ValueKey('github_source_show_create_form_btn'),
              onPressed: _busy
                  ? null
                  : () => setState(() => _createFormExpanded = true),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(l10n.t('githubSource.createTitle')),
            ),
          ],
          if (_showCreateForm) ...[
            const SizedBox(height: StudioSpacing.md),
            Text(
              l10n.t('githubSource.createTitle'),
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: StudioSpacing.xs),
            Flex(
              direction: compact ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: compact
                  ? CrossAxisAlignment.stretch
                  : CrossAxisAlignment.start,
              children: [
                if (compact)
                  repositoryNameInput
                else
                  Expanded(child: repositoryNameInput),
                SizedBox(
                  height: compact ? StudioSpacing.sm : 0,
                  width: compact ? 0 : StudioSpacing.sm,
                ),
                createRepositoryButton,
              ],
            ),
            const SizedBox(height: StudioSpacing.xs),
            Row(
              children: [
                Switch.adaptive(
                  key: _privateToggleKey,
                  value: _createPrivate,
                  onChanged: (_privateOnly || _busy || _creating)
                      ? null
                      : (value) => setState(() => _createPrivate = value),
                ),
                const SizedBox(width: StudioSpacing.xs),
                Expanded(
                  child: Text(
                    _createPrivate
                        ? l10n.t('publish.ghCreateRepoPrivateLabel')
                        : l10n.t('publish.ghPublicBadge'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}

String _repositoryWarningText(StudioLocalizations l10n, String warning) {
  final messages = <String>[];
  if (warning.split(',').contains('repo_scope')) {
    messages.add(l10n.t('githubSource.repoScopeWarning'));
  }
  if (warning.split(',').contains('sso')) {
    messages.add(l10n.t('githubSource.ssoWarning'));
  }
  if (warning.split(',').contains('app_not_installed')) {
    messages.add(l10n.t('githubSource.appNotInstalledWarning'));
  }
  if (warning.split(',').contains('app_pending_org_approval') ||
      warning.split(',').contains('org_approval_pending')) {
    messages.add(l10n.t('githubSource.appPendingOrgApprovalWarning'));
  }
  if (warning.split(',').contains('app_installation_unverified')) {
    messages.add(l10n.t('githubSource.appInstallationUnverifiedWarning'));
  }
  if (warning.split(',').contains('app_repository_access')) {
    messages.add(l10n.t('githubSource.appRepositoryAccessWarning'));
  }
  return messages.join(' ');
}
