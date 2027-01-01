import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'github_token_destination_guard.dart';
import 'host_secret_store.dart';
import 'github_oauth_service.dart';
import 'incremental_publish.dart';

class GitHubPagesStatus {
  final bool connected;
  final String? username;
  final String? repoName;
  final String branch;
  final List<String> repositories;
  final String? authMode; // 'oauth' | 'token' | 'username'

  const GitHubPagesStatus({
    required this.connected,
    this.username,
    this.repoName,
    this.branch = 'gh-pages',
    this.repositories = const [],
    this.authMode,
  });
}

class GitHubRepoSummary {
  final int? id;
  final String fullName;
  final String name;
  final String owner;
  final String ownerType;
  final bool isPrivate;
  final bool canPush;
  final String defaultBranch;
  final String description;
  final String htmlUrl;

  const GitHubRepoSummary({
    this.id,
    required this.fullName,
    required this.name,
    required this.owner,
    this.ownerType = '',
    required this.isPrivate,
    this.canPush = false,
    required this.defaultBranch,
    this.description = '',
    this.htmlUrl = '',
  });

  factory GitHubRepoSummary.fromJson(Map<String, dynamic> json) {
    final fullName = (json['full_name'] as String? ?? '').trim();
    final parts = fullName.split('/');
    final ownerMap = json['owner'];
    final permissions = json['permissions'];
    final owner = ownerMap is Map<String, dynamic>
        ? (ownerMap['login'] as String? ??
              (parts.isNotEmpty ? parts.first : ''))
        : (parts.isNotEmpty ? parts.first : '');
    final ownerType = ownerMap is Map<String, dynamic>
        ? (ownerMap['type'] as String? ?? '').trim()
        : '';
    final name =
        (json['name'] as String? ?? (parts.length > 1 ? parts[1] : fullName))
            .trim();
    final defaultBranch = (json['default_branch'] as String? ?? 'main').trim();
    return GitHubRepoSummary(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}'),
      fullName: fullName,
      name: name,
      owner: owner,
      ownerType: ownerType,
      isPrivate: json['private'] == true,
      canPush: permissions is Map && permissions['push'] == true,
      defaultBranch: defaultBranch.isEmpty ? 'main' : defaultBranch,
      description: (json['description'] as String? ?? '').trim(),
      htmlUrl: (json['html_url'] as String? ?? '').trim(),
    );
  }
}

class GitHubInstallation {
  final int id;
  final String accountLogin;
  final String accountType;
  final String repositorySelection;
  final String? htmlUrl;
  final String? suspendedAt;

  const GitHubInstallation({
    required this.id,
    required this.accountLogin,
    this.accountType = 'User',
    this.repositorySelection = 'selected',
    this.htmlUrl,
    this.suspendedAt,
  });

  bool get isOrganization => accountType.toLowerCase() == 'organization';
  bool get isSuspended => suspendedAt != null && suspendedAt!.trim().isNotEmpty;
  bool get hasAllRepositories => repositorySelection == 'all';

  factory GitHubInstallation.fromJson(Map<String, dynamic> json) {
    final account = json['account'];
    final accountMap = account is Map<String, dynamic> ? account : const {};
    return GitHubInstallation(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      accountLogin: (accountMap['login'] as String? ?? '').trim(),
      accountType: (accountMap['type'] as String? ?? 'User').trim(),
      repositorySelection:
          (json['repository_selection'] as String? ?? 'selected').trim(),
      htmlUrl: (json['html_url'] as String?)?.trim(),
      suspendedAt: (json['suspended_at'] as String?)?.trim(),
    );
  }
}

bool _hasGitHubRepoScope(String? scopesHeader) {
  if (scopesHeader == null) return false;
  return scopesHeader
      .split(RegExp(r'[,\s]+'))
      .any((scope) => scope.trim() == 'repo');
}

bool _isGitHubAppUserToken(String token) => token.startsWith('ghu_');

class GitHubRepoSyncStatus {
  final String repoFullName;
  final String branch;
  final bool repoExists;
  final bool branchExists;
  final bool isPrivate;
  final String htmlUrl;
  final String? headCommitSha;
  final String? lastCommitMessage;
  final String? lastCommitDateIso;
  final bool hasBackupContent;
  final bool hasThemeFiles;
  final String? remoteThemeId;
  final int remoteFileCount;
  final int localChangedCount;
  final int localUnchangedCount;
  final int remoteThemeFileCount;

  const GitHubRepoSyncStatus({
    required this.repoFullName,
    required this.branch,
    required this.repoExists,
    required this.branchExists,
    this.isPrivate = false,
    this.htmlUrl = '',
    this.headCommitSha,
    this.lastCommitMessage,
    this.lastCommitDateIso,
    this.hasBackupContent = false,
    this.hasThemeFiles = false,
    this.remoteThemeId,
    this.remoteFileCount = 0,
    this.localChangedCount = 0,
    this.localUnchangedCount = 0,
    this.remoteThemeFileCount = 0,
  });

  bool get hasLocalChanges => localChangedCount > 0;
  int get changedCount => localChangedCount;
  int get unchangedCount => localUnchangedCount;
}

class GitHubPullResult {
  final String repoFullName;
  final String branch;
  final String commitSha;
  final String? commitMessage;
  final Map<String, dynamic>? contentBundle;
  final Map<String, dynamic>? backupManifest;
  final Map<String, Map<String, Uint8List>> themeBundles;
  final int pulledFileCount;

  const GitHubPullResult({
    required this.repoFullName,
    required this.branch,
    required this.commitSha,
    this.commitMessage,
    this.contentBundle,
    this.backupManifest,
    this.themeBundles = const {},
    this.pulledFileCount = 0,
  });
}

/// The repository API can fail after authentication. Keep transport details
/// (URLs, headers, socket messages) out of [ApiException.toString].
enum GitHubRequestFailure { dns, connection, timeout, http }

class GitHubRequestException extends ApiException {
  final GitHubRequestFailure failure;
  final bool rateLimited;

  const GitHubRequestException(
    this.failure,
    super.message, {
    super.statusCode,
    this.rateLimited = false,
  });
}

class GitHubPagesPublisher {
  static const _apiRoot = 'https://api.github.com';
  static const gitHubAppSlug = 'asan-studio-app';
  static const gitHubAppInstallUrl =
      'https://github.com/apps/$gitHubAppSlug/installations/new';
  static const _tokenKey = 'github.pages.token';
  static const _prefRepoKey = 'studio-github-repo-v1';
  static const _prefBackupRepoKey = 'studio-github-backup-repo-v1';
  static const _prefBranchKey = 'studio-github-branch-v1';
  static const _prefUserKey = 'studio-github-user-v1';
  static const _prefAuthModeKey = 'studio-github-auth-mode-v1';

  final http.Client _http;
  final HostSecretStore _secrets;

  String? _cachedToken;
  Future<String?>? _tokenRead;
  int _credentialRevision = 0;
  void _credentialsChanged() {
    _credentialRevision++;
    _tokenRead = null;
    _installations = const [];
    _repositories = const [];
    repositoryWarning = null;
  }

  void _checkAccount(int revision) {
    if (revision != _credentialRevision) {
      throw const ApiException('GitHub account changed. Refresh repositories.');
    }
  }

  final Future<GitHubTokenPair> Function(String)? refreshToken;
  String? _username;
  String? _repoName;
  String? _backupRepoName;
  String _branch = 'gh-pages';
  List<String> _repositories = const [];
  String? repositoryWarning;
  List<GitHubInstallation> _installations = const [];
  List<GitHubInstallation> get gitHubInstallations => _installations;

  String gitHubAppManageUrl([int? installationId]) {
    final installation = installationId == null
        ? _installations.firstOrNull
        : _installations.where((item) => item.id == installationId).firstOrNull;
    if (installation != null && installation.id > 0) {
      final id = installation.id;
      final personalPath = '/settings/installations/$id';
      final orgPath =
          '/organizations/${installation.accountLogin}$personalPath';
      final uri = Uri.tryParse(installation.htmlUrl ?? '');
      if (uri != null &&
          uri.scheme == 'https' &&
          uri.authority == 'github.com' &&
          !uri.hasQuery &&
          !uri.hasFragment &&
          (uri.path == personalPath ||
              (installation.isOrganization && uri.path == orgPath))) {
        return uri.toString();
      }
      return Uri.https('github.com', personalPath).toString();
    }
    return 'https://github.com/apps/$gitHubAppSlug';
  }

  GitHubPagesPublisher({
    http.Client? httpClient,
    this.refreshToken,
    HostSecretStore? secretStore,
  }) : _http = GitHubTokenDestinationGuard(httpClient ?? http.Client()),
       _secrets = secretStore ?? PlatformHostSecretStore();

  Future<String?> _currentToken() async {
    final pending = _tokenRead;
    if (pending != null) return pending;
    final read = _readAndRefreshToken();
    _tokenRead = read;
    try {
      return await read;
    } finally {
      if (identical(_tokenRead, read)) _tokenRead = null;
    }
  }

  Future<String?> _readAndRefreshToken() async {
    final revision = _credentialRevision;
    final raw = await _secrets.readSecret(_tokenKey);
    if (revision != _credentialRevision || raw == null) return null;
    if (!raw.startsWith('{')) return raw;
    final pair = GitHubTokenPair.fromStorage(
      jsonDecode(raw) as Map<String, dynamic>,
    );
    final now = DateTime.now();
    if (pair.expiresAt?.isAfter(now.add(const Duration(seconds: 30))) !=
        false) {
      return pair.accessToken;
    }
    final refresh = pair.refreshToken;
    if (refresh == null || pair.refreshExpiresAt?.isAfter(now) == false) {
      throw const ApiException('GitHub access expired. Sign in again.');
    }
    final rotate = refreshToken ?? GitHubOAuthService().refreshDeviceToken;
    final rotated = await rotate(refresh);
    if (revision != _credentialRevision) return null;
    await _secrets.writeSecret(_tokenKey, rotated.encode());
    if (revision != _credentialRevision) return null;
    _cachedToken = rotated.accessToken;
    return rotated.accessToken;
  }

  bool get hasToken => _cachedToken != null && _cachedToken!.isNotEmpty;

  static String normalizeUsername(String raw) {
    var clean = raw.trim().replaceFirst(RegExp(r'^@+'), '');
    if (clean.startsWith('http://') || clean.startsWith('https://')) {
      final uri = Uri.tryParse(clean);
      if (uri != null &&
          (uri.host.toLowerCase() == 'github.com' ||
              uri.host.toLowerCase() == 'www.github.com') &&
          uri.pathSegments.isNotEmpty) {
        clean = uri.pathSegments.first.trim();
      }
    }
    if (clean.contains('/')) {
      clean = clean.split('/').first.trim();
    }
    return clean;
  }

  static String normalizeRepoName(String raw, {String? username}) {
    final trimmed = raw.trim();
    if (trimmed.isNotEmpty) {
      final cleaned = trimmed
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9._-]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      if (cleaned.isNotEmpty) {
        return cleaned.length > 100 ? cleaned.substring(0, 100) : cleaned;
      }
    }
    if (username != null && username.isNotEmpty) {
      return '${username.toLowerCase()}.github.io';
    }
    return 'asan-studio-site';
  }

  /// Resolves user input (`repo`, `owner/repo`, or GitHub URL) into explicit `(owner, repo)`.
  static ({String owner, String repo}) resolveTargetOwnerAndRepo(
    String? raw, {
    required String defaultOwner,
    required String fallbackSlug,
  }) {
    var input = (raw ?? '').trim();
    if (input.startsWith('http://') || input.startsWith('https://')) {
      final uri = Uri.tryParse(input);
      if (uri != null &&
          (uri.host.toLowerCase() == 'github.com' ||
              uri.host.toLowerCase() == 'www.github.com')) {
        final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
        if (segs.length >= 2) {
          input = '${segs[0]}/${segs[1]}';
        }
      }
    }
    if (input.endsWith('.git')) {
      input = input.substring(0, input.length - 4);
    }
    input = input.replaceAll(RegExp(r'^/+|/+$'), '');
    if (input.contains('/')) {
      final parts = input.split('/').where((p) => p.trim().isNotEmpty).toList();
      if (parts.length >= 2) {
        final parsedOwner = parts.first.trim();
        final parsedRepo = normalizeRepoName(parts[1], username: parsedOwner);
        if (parsedOwner.isNotEmpty && parsedRepo.isNotEmpty) {
          return (owner: parsedOwner, repo: parsedRepo);
        }
      }
    }
    final fallback = normalizeRepoName(
      input.isNotEmpty ? input : fallbackSlug,
      username: defaultOwner,
    );
    return (owner: defaultOwner, repo: fallback);
  }

  Future<GitHubPagesStatus> loadStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _repoName = prefs.getString(_prefRepoKey);
    _backupRepoName = prefs.getString(_prefBackupRepoKey);
    _branch = prefs.getString(_prefBranchKey) ?? 'gh-pages';
    try {
      _cachedToken = await _currentToken();
    } catch (_) {
      // Credentials can still be renewed later after a temporary outage.
      _cachedToken = null;
    }
    _username = prefs.getString(_prefUserKey);
    final authMode = prefs.getString(_prefAuthModeKey);

    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      if (_username == null || _username!.isEmpty) {
        try {
          await _fetchUserAndRepos(_cachedToken!);
        } on ApiException catch (e) {
          if (e.statusCode == 401) {
            await disconnect();
            return GitHubPagesStatus(
              connected: false,
              repoName: _repoName,
              branch: _branch,
            );
          }
        }
      }
      return GitHubPagesStatus(
        connected: true,
        username: _username,
        repoName: _repoName,
        branch: _branch,
        repositories: _repositories,
        authMode: authMode == 'oauth' ? 'oauth' : 'token',
      );
    }

    if (authMode == 'username' && _username != null && _username!.isNotEmpty) {
      return GitHubPagesStatus(
        connected: true,
        username: _username,
        repoName: _repoName,
        branch: _branch,
        repositories: _repositories,
        authMode: 'username',
      );
    }

    _username = null;
    _repositories = const [];
    return GitHubPagesStatus(
      connected: false,
      repoName: _repoName,
      branch: _branch,
    );
  }

  Future<GitHubPagesStatus> connectWithUsername({
    required String username,
    String? repoName,
    String? branch,
  }) async {
    final clean = normalizeUsername(username);
    if (!RegExp(
      r'^[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}$',
    ).hasMatch(clean)) {
      throw const ApiException('Please enter a valid GitHub username.');
    }

    final userJson = await _requestJson(
      'GET',
      '/users/${Uri.encodeComponent(clean)}',
    );
    final login = (userJson['login'] as String?)?.trim() ?? '';
    if (login.isEmpty) {
      throw const ApiException('Could not find that GitHub username.');
    }

    _credentialsChanged();
    _cachedToken = null;
    await _secrets.deleteSecret(_tokenKey);
    _username = login;

    try {
      final reposList = await _requestList(
        'GET',
        '/users/${Uri.encodeComponent(login)}/repos?per_page=100&sort=updated',
      );
      _repositories = reposList
          .whereType<Map<String, dynamic>>()
          .map(
            (item) =>
                (item['full_name'] as String?) ?? (item['name'] as String?),
          )
          .whereType<String>()
          .toList();
    } catch (_) {
      _repositories = const [];
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserKey, _username!);
    await prefs.setString(_prefAuthModeKey, 'username');
    if (repoName != null && repoName.trim().isNotEmpty) {
      final resolved = resolveTargetOwnerAndRepo(
        repoName,
        defaultOwner: _username!,
        fallbackSlug: repoName,
      );
      _repoName = resolved.owner == _username
          ? resolved.repo
          : '${resolved.owner}/${resolved.repo}';
      await prefs.setString(_prefRepoKey, _repoName!);
    }
    if (branch != null && branch.trim().isNotEmpty) {
      _branch = branch.trim();
      await prefs.setString(_prefBranchKey, _branch);
    }

    return GitHubPagesStatus(
      connected: true,
      username: _username,
      repoName: _repoName,
      branch: _branch,
      repositories: _repositories,
      authMode: 'username',
    );
  }

  Future<GitHubPagesStatus> connect({
    required String token,
    String? repoName,
    String? branch,
    String authMode = 'token',
    GitHubTokenPair? tokenPair,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      throw const ApiException('Please enter your GitHub access token.');
    }
    final normalizedMode = authMode == 'oauth' ? 'oauth' : 'token';
    await _fetchUserAndRepos(cleanToken, connecting: true);
    await _secrets.writeSecret(_tokenKey, tokenPair?.encode() ?? cleanToken);
    _cachedToken = cleanToken;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserKey, _username!);
    await prefs.setString(_prefAuthModeKey, normalizedMode);
    if (repoName != null && repoName.trim().isNotEmpty) {
      final resolved = resolveTargetOwnerAndRepo(
        repoName,
        defaultOwner: _username!,
        fallbackSlug: repoName,
      );
      _repoName = resolved.owner == _username
          ? resolved.repo
          : '${resolved.owner}/${resolved.repo}';
      await prefs.setString(_prefRepoKey, _repoName!);
    }
    if (branch != null && branch.trim().isNotEmpty) {
      _branch = branch.trim();
      await prefs.setString(_prefBranchKey, _branch);
    }

    return GitHubPagesStatus(
      connected: true,
      username: _username,
      repoName: _repoName,
      branch: _branch,
      repositories: _repositories,
      authMode: normalizedMode,
    );
  }

  Future<GitHubPagesStatus> selectRepository(String repoName) async {
    final trimmed = repoName.trim();
    final prefs = await SharedPreferences.getInstance();
    final authMode = prefs.getString(_prefAuthModeKey);
    if (trimmed.isEmpty) {
      _repoName = null;
      await prefs.remove(_prefRepoKey);
    } else if (_username != null && _username!.isNotEmpty) {
      final resolved = resolveTargetOwnerAndRepo(
        trimmed,
        defaultOwner: _username!,
        fallbackSlug: trimmed,
      );
      _repoName = '${resolved.owner}/${resolved.repo}';
      await prefs.setString(_prefRepoKey, _repoName!);
    } else {
      _repoName = trimmed;
      await prefs.setString(_prefRepoKey, _repoName!);
    }
    return GitHubPagesStatus(
      connected:
          (_cachedToken != null && _cachedToken!.isNotEmpty) ||
          (authMode == 'username' &&
              _username != null &&
              _username!.isNotEmpty),
      username: _username,
      repoName: _repoName,
      branch: _branch,
      repositories: _repositories,
      authMode: authMode,
    );
  }

  Future<GitHubRepoSummary> createRepository({
    required String repoName,
    bool isPrivate = false,
    String description = 'Static site repository created by Asan Studio',
  }) async {
    final token = await _currentToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Sign in with GitHub or connect a token first.');
    }
    if (_username == null || _username!.isEmpty) {
      await _fetchUserAndRepos(token);
    }
    final resolved = resolveTargetOwnerAndRepo(
      repoName,
      defaultOwner: _username!,
      fallbackSlug: repoName,
    );
    final meta = await _createRepositoryOnHost(
      owner: resolved.owner,
      repo: resolved.repo,
      token: token,
      description: description,
      isPrivate: isPrivate,
    );
    final created = GitHubRepoSummary.fromJson({
      ...meta,
      if (!meta.containsKey('full_name'))
        'full_name': '${resolved.owner}/${resolved.repo}',
      if (!meta.containsKey('name')) 'name': resolved.repo,
    });
    _repositories = [
      created.fullName,
      ..._repositories.where((r) => r != created.fullName),
    ];
    _repoName = created.fullName;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefRepoKey, _repoName!);
    return created;
  }

  String? get backupRepositoryName => _backupRepoName;

  Future<GitHubRepoSummary> verifyPrivateWritableRepository(
    String repoFullName,
  ) async {
    final token = _cachedToken ?? await _secrets.readSecret(_tokenKey);
    if (token == null || token.isEmpty) {
      throw const ApiException(
        'Sign in with GitHub before selecting a backup destination.',
      );
    }
    final normalized = normalizeRepoReference(
      repoFullName,
      defaultOwner: _username,
    );
    if (normalized.isEmpty || !normalized.contains('/')) {
      throw const ApiException(
        'Select an existing GitHub repository as the backup destination.',
      );
    }
    return _verifyPrivateWritableRepository(normalized, token: token);
  }

  Future<GitHubRepoSummary> _verifyPrivateWritableRepository(
    String repoFullName, {
    required String token,
  }) async {
    Map<String, dynamic> metadata;
    try {
      metadata = await _requestJson(
        'GET',
        '/repos/$repoFullName',
        token: token,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        throw ApiException(
          'Backup repository "$repoFullName" was not found. Select an existing private repository with write access.',
          statusCode: 404,
        );
      }
      if (e.statusCode == 403) {
        throw ApiException(
          'GitHub denied access to "$repoFullName". Sign in with an account that can access and write to this private repository.',
          statusCode: 403,
        );
      }
      rethrow;
    }
    final summary = GitHubRepoSummary.fromJson(metadata);
    if (!summary.isPrivate) {
      throw ApiException(
        '"$repoFullName" is public. Choose a private GitHub repository for backups.',
      );
    }
    if (!summary.canPush) {
      throw ApiException(
        'GitHub does not report write access to "$repoFullName". Grant push access or choose another private repository.',
      );
    }
    return summary;
  }

  Future<Map<String, dynamic>> _requestBackupMutation(
    String repoFullName,
    String method,
    String path, {
    required String token,
    Map<String, dynamic>? body,
  }) async {
    await _verifyPrivateWritableRepository(repoFullName, token: token);
    try {
      return await _requestJson(method, path, token: token, body: body);
    } on ApiException catch (e) {
      if (e.statusCode == 403) {
        throw ApiException(
          'GitHub denied a backup write to "$repoFullName". Grant push access to this account or choose another private repository. Details: ${e.message}',
          statusCode: 403,
        );
      }
      if (e.statusCode == 401) {
        throw const ApiException(
          'GitHub sign-in expired before the backup write. Sign in again and retry.',
          statusCode: 401,
        );
      }
      rethrow;
    }
  }

  Future<GitHubPagesStatus> selectBackupRepository(String repoFullName) async {
    final verified = await verifyPrivateWritableRepository(repoFullName);
    _backupRepoName = verified.fullName;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefBackupRepoKey, _backupRepoName!);
    return GitHubPagesStatus(
      connected: hasToken,
      username: _username,
      repoName: _repoName,
      branch: _branch,
      repositories: _repositories,
      authMode: prefs.getString(_prefAuthModeKey),
    );
  }

  Future<void> disconnect() async {
    _credentialsChanged();
    _cachedToken = null;
    _username = null;
    await _secrets.deleteSecret(_tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserKey);
    await prefs.remove(_prefAuthModeKey);
  }

  Future<void> _fetchUserAndRepos(
    String token, {
    bool connecting = false,
  }) async {
    final revision = _credentialRevision;
    final userJson = await _requestJson('GET', '/user', token: token);
    _checkAccount(revision);
    final login = userJson['login'];
    if (login is! String || login.isEmpty) {
      throw const ApiException('Could not verify GitHub user account.');
    }
    if (connecting) _credentialsChanged();
    _username = login;
    // Only installation endpoints verify the App's repository grant.
    if (_isGitHubAppUserToken(token)) return;
    final account = _credentialRevision;
    List<String> repositories;
    try {
      final reposList = await _requestList(
        'GET',
        '/user/repos?per_page=100&sort=updated&visibility=all&affiliation=owner,collaborator,organization_member',
        token: token,
      );
      repositories = reposList
          .whereType<Map<String, dynamic>>()
          .map(
            (item) =>
                (item['full_name'] as String?) ?? (item['name'] as String?),
          )
          .whereType<String>()
          .toList();
    } catch (_) {
      // The selector refreshes directly and surfaces actionable API errors.
      // Keep valid sign-in state through temporary listing outages.
      repositories = const [];
    }
    _checkAccount(account);
    _repositories = repositories;
  }

  /// Parses `owner/repo` or `https://github.com/owner/repo(.git)` into canonical `owner/repo`.
  static String normalizeRepoReference(String raw, {String? defaultOwner}) {
    var input = raw.trim();
    if (input.isEmpty) {
      throw const ApiException(
        'Please enter a GitHub repository (owner/repo).',
      );
    }
    if (input.startsWith('http://') || input.startsWith('https://')) {
      final uri = Uri.tryParse(input);
      if (uri == null ||
          (uri.host.toLowerCase() != 'github.com' &&
              uri.host.toLowerCase() != 'www.github.com')) {
        throw const ApiException('Invalid GitHub repository URL.');
      }
      final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
      if (segs.length < 2) {
        throw const ApiException(
          'GitHub URL must include owner and repository name.',
        );
      }
      input = '${segs[0]}/${segs[1]}';
    }
    if (input.endsWith('.git')) {
      input = input.substring(0, input.length - 4);
    }
    input = input.replaceAll(RegExp(r'^/+|/+$'), '');
    if (!input.contains('/') &&
        defaultOwner != null &&
        defaultOwner.isNotEmpty) {
      input = '$defaultOwner/$input';
    }
    if (!RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$').hasMatch(input)) {
      throw const ApiException('Repository must be in owner/repo format.');
    }
    return input;
  }

  /// Lists repositories accessible to the connected GitHub account or public repos for username.
  Future<List<GitHubRepoSummary>> listUserRepositories() async {
    final revision = _credentialRevision;
    final token = await _currentToken();
    _checkAccount(revision);
    final warnings = <String>{};
    final installations = <GitHubInstallation>[];
    final repositories = <GitHubRepoSummary>[];
    final ids = <int>{};
    final names = <String>{};
    void collect(List<Map<String, dynamic>> items) {
      for (final item in items) {
        final repo = GitHubRepoSummary.fromJson(item);
        if (repo.fullName.isEmpty || (repo.id != null && !ids.add(repo.id!))) {
          continue;
        }
        if (names.add(repo.fullName.toLowerCase())) repositories.add(repo);
      }
    }

    if (token == null || token.isEmpty) {
      final user = _username;
      if (user == null || user.isEmpty) {
        throw const ApiException('Enter your GitHub username first.');
      }
      repositories.addAll(await listRepositoriesForUser(user));
    } else if (_isGitHubAppUserToken(token)) {
      // Never fall back to /user/repos on failure: it cannot verify the grant.
      try {
        final items = await _installationPages(
          token,
          revision,
          '/user/installations',
          'installations',
        );
        final seen = <int>{};
        for (final item in items) {
          final installation = GitHubInstallation.fromJson(item);
          if (installation.id <= 0) {
            throw const ApiException('Invalid GitHub installation ID.');
          }
          if (seen.add(installation.id)) installations.add(installation);
        }
        if (installations.isEmpty) warnings.add('app_not_installed');
      } on ApiException catch (error) {
        warnings.add(_accessWarning(error, lookup: true));
      }
      for (final installation in installations) {
        if (installation.isSuspended) {
          warnings.add('app_repository_access');
          continue;
        }
        try {
          collect(
            await _installationPages(
              token,
              revision,
              '/user/installations/${installation.id}/repositories',
              'repositories',
            ),
          );
        } on ApiException catch (error) {
          // One restricted organization must not hide other installations.
          warnings.add(_accessWarning(error));
        }
      }
      if (repositories.isEmpty &&
          warnings.isEmpty &&
          installations.any((item) => !item.hasAllRepositories)) {
        warnings.add('app_repository_access');
      }
    } else {
      final prefs = await SharedPreferences.getInstance();
      final isOAuth = prefs.getString(_prefAuthModeKey) == 'oauth';
      for (var page = 1; ; page++) {
        _checkAccount(revision);
        final response = await _send(
          'GET',
          '/user/repos?per_page=100&sort=updated&visibility=all&affiliation=owner,collaborator,organization_member&page=$page',
          token: token,
        );
        final scopes = response.headers['x-oauth-scopes'];
        if (isOAuth && scopes != null && !_hasGitHubRepoScope(scopes)) {
          warnings.add('repo_scope');
        }
        if (response.headers['x-github-sso']?.isNotEmpty == true) {
          warnings.add('sso');
        }
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! List<dynamic>) {
          throw const ApiException('Invalid GitHub list response format.');
        }
        collect(decoded.whereType<Map<String, dynamic>>().toList());
        if (!_hasNextPage(response)) break;
      }
    }
    // Commit the entire snapshot only after every page has been checked.
    _checkAccount(revision);
    _installations = List.unmodifiable(installations);
    repositoryWarning = warnings.isEmpty ? null : warnings.join(',');
    _repositories = repositories.map((repo) => repo.fullName).toList();
    return repositories;
  }

  static String _accessWarning(ApiException error, {bool lookup = false}) {
    final message = error.message.toLowerCase();
    if (error.statusCode != 403 || message.contains('rate limit')) throw error;
    if (message.contains('pending approval') ||
        message.contains('awaiting approval') ||
        message.contains('approval is required')) {
      return 'app_pending_org_approval';
    }
    return lookup ? 'app_installation_unverified' : 'app_repository_access';
  }

  static bool _hasNextPage(http.Response response) =>
      RegExp(r';\s*rel="next"').hasMatch(response.headers['link'] ?? '');

  Future<List<Map<String, dynamic>>> _installationPages(
    String token,
    int revision,
    String path,
    String field,
  ) async {
    final result = <Map<String, dynamic>>[];
    for (var page = 1; ; page++) {
      _checkAccount(revision);
      final response = await _send(
        'GET',
        '$path?per_page=100&page=$page',
        token: token,
      );
      _checkAccount(revision);
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic> || decoded[field] is! List) {
        throw ApiException('Invalid GitHub $field response format.');
      }
      final items = decoded[field] as List<dynamic>;
      for (final item in items) {
        if (item is! Map<String, dynamic>) {
          throw ApiException('Invalid GitHub $field entry.');
        }
        result.add(item);
      }
      // Follow the pagination signal, never a server-supplied URL with a token.
      if (response.headers.containsKey('link')) {
        if (!_hasNextPage(response)) break;
      } else {
        final total = decoded['total_count'];
        if (items.isEmpty ||
            (total is int ? result.length >= total : items.length < 100)) {
          break;
        }
      }
    }
    return result;
  }

  Future<List<GitHubRepoSummary>> listRepositoriesForUser(
    String username,
  ) async {
    final clean = normalizeUsername(username);
    if (clean.isEmpty) return const [];
    final reposList = await _requestList(
      'GET',
      '/users/${Uri.encodeComponent(clean)}/repos?per_page=100&sort=updated',
    );
    return reposList
        .whereType<Map<String, dynamic>>()
        .map(GitHubRepoSummary.fromJson)
        .where((r) => r.fullName.isNotEmpty)
        .toList();
  }

  /// Fetches all theme files from a public or private GitHub repository using the Git Trees & Blobs API.
  Future<Map<String, Uint8List>> fetchRepoThemeFiles({
    required String repoFullName,
    String? branch,
    String? subdirectory,
    bool requireAuth = false,
    String? accessToken,
    void Function(String ref)? onResolvedRef,
  }) async {
    try {
      return await _fetchRepoThemeFiles(
        repoFullName: repoFullName,
        branch: branch,
        subdirectory: subdirectory,
        requireAuth: requireAuth,
        accessToken: accessToken,
        onResolvedRef: onResolvedRef,
      );
    } on TypeError {
      // A syntactically valid provider JSON response can still have an
      // invalid field type. Keep decoder internals out of the import UI.
      throw const ApiException('Invalid GitHub API response format.');
    }
  }

  Future<Map<String, Uint8List>> _fetchRepoThemeFiles({
    required String repoFullName,
    String? branch,
    String? subdirectory,
    required bool requireAuth,
    String? accessToken,
    void Function(String ref)? onResolvedRef,
  }) async {
    final token = (accessToken != null && accessToken.isNotEmpty)
        ? accessToken
        : await _currentToken();
    if (requireAuth && (token == null || token.isEmpty)) {
      throw const ApiException('Connect your GitHub account first.');
    }
    final normalizedRepo = normalizeRepoReference(
      repoFullName,
      defaultOwner: _username,
    );
    final repoMeta = await _requestJson(
      'GET',
      '/repos/$normalizedRepo',
      token: token,
    );
    final targetBranch = (branch != null && branch.trim().isNotEmpty)
        ? branch.trim()
        : ((repoMeta['default_branch'] as String?)?.trim().isNotEmpty == true
              ? (repoMeta['default_branch'] as String).trim()
              : 'main');

    onResolvedRef?.call(targetBranch);
    final treeJson = await _requestJson(
      'GET',
      '/repos/$normalizedRepo/git/trees/${Uri.encodeComponent(targetBranch)}?recursive=1',
      token: token,
    );
    final entries = (treeJson['tree'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((e) => e['type'] == 'blob')
        .toList();

    final rawSub = (subdirectory ?? '')
        .trim()
        .replaceAll('\\', '/')
        .replaceAll(RegExp(r'^/+|/+$'), '');
    final subPrefix = rawSub.isNotEmpty ? '$rawSub/' : '';

    final targets = <({String relPath, String sha})>[];
    var totalSize = 0;
    const maxSingleBytes = 15 * 1024 * 1024;
    const maxTotalBytes = 64 * 1024 * 1024;

    for (final entry in entries) {
      final fullPath = (entry['path'] as String? ?? '').trim();
      final sha = (entry['sha'] as String? ?? '').trim();
      final size = (entry['size'] as num?)?.toInt() ?? 0;
      if (fullPath.isEmpty || sha.isEmpty) continue;

      String relPath = fullPath;
      if (subPrefix.isNotEmpty) {
        if (!fullPath.startsWith(subPrefix)) continue;
        relPath = fullPath.substring(subPrefix.length);
      }
      if (relPath.isEmpty ||
          relPath.startsWith('.git/') ||
          relPath == '.gitignore' ||
          relPath == '.gitattributes' ||
          relPath.startsWith('node_modules/') ||
          relPath.startsWith('.dart_tool/')) {
        continue;
      }
      if (size > maxSingleBytes) continue;
      totalSize += size;
      if (totalSize > maxTotalBytes) {
        throw const ApiException(
          'Theme repository exceeds the 64 MiB import limit.',
        );
      }
      targets.add((relPath: relPath, sha: sha));
    }

    if (targets.isEmpty) {
      throw const ApiException(
        'No theme files found in the selected GitHub repository.',
      );
    }

    final files = <String, Uint8List>{};
    const batchSize = 6;
    for (var i = 0; i < targets.length; i += batchSize) {
      final end = (i + batchSize) > targets.length
          ? targets.length
          : (i + batchSize);
      final batch = targets.sublist(i, end);
      await Future.wait(
        batch.map((item) async {
          final blob = await _requestJson(
            'GET',
            '/repos/$normalizedRepo/git/blobs/${item.sha}',
            token: token,
          );
          final encoding = (blob['encoding'] as String? ?? '').toLowerCase();
          final content = blob['content'] as String? ?? '';
          if (encoding == 'base64') {
            final cleanB64 = content.replaceAll(RegExp(r'\s+'), '');
            files[item.relPath] = Uint8List.fromList(base64Decode(cleanB64));
          } else {
            files[item.relPath] = Uint8List.fromList(utf8.encode(content));
          }
        }),
      );
    }
    return files;
  }

  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'gh-pages',
    void Function(String message)? onProgress,
  }) async {
    final token = await _currentToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Connect your GitHub account first.');
    }
    if (_username == null || _username!.isEmpty) {
      await _fetchUserAndRepos(token);
    }
    final resolved = resolveTargetOwnerAndRepo(
      (repoNameOverride?.trim().isNotEmpty ?? false)
          ? repoNameOverride
          : _repoName,
      defaultOwner: _username!,
      fallbackSlug: derivedRepoSlug,
    );
    final owner = resolved.owner;
    final repo = resolved.repo;
    final targetBranch = branch.trim().isNotEmpty ? branch.trim() : 'gh-pages';

    final prefs = await SharedPreferences.getInstance();
    _repoName = '$owner/$repo';
    _branch = targetBranch;
    await prefs.setString(_prefRepoKey, _repoName!);
    await prefs.setString(_prefBranchKey, targetBranch);

    final sanitized = IncrementalPublishHelper.validateBuildFiles(rawFiles);
    final isUserRootSite =
        repo.toLowerCase() == '${owner.toLowerCase()}.github.io';
    final preparedFiles = <String, Uint8List>{
      ...(isUserRootSite
          ? sanitized
          : IncrementalPublishHelper.rewriteSubpathLinks(sanitized, '/$repo')),
      '.nojekyll': Uint8List(0),
    };

    onProgress?.call('Checking GitHub repository ($owner/$repo)...');
    Map<String, dynamic>? repoMeta;
    try {
      repoMeta = await _requestJson('GET', '/repos/$owner/$repo', token: token);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      onProgress?.call('Creating new GitHub repository "$owner/$repo"...');
      repoMeta = await _createRepositoryOnHost(
        owner: owner,
        repo: repo,
        token: token,
        description: 'Static site published by Asan Studio',
      );
    }

    final defaultBranch = (repoMeta['default_branch'] as String?) ?? 'main';

    // Ensure branch ref and fetch existing recursive Git tree
    String? headCommitSha;
    var branchExists = true;
    try {
      final refJson = await _requestJson(
        'GET',
        '/repos/$owner/$repo/git/ref/heads/$targetBranch',
        token: token,
      );
      headCommitSha =
          (refJson['object'] as Map<String, dynamic>?)?['sha'] as String?;
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 409) {
        branchExists = false;
      } else {
        rethrow;
      }
    }

    if (!branchExists || headCommitSha == null) {
      // Check whether repository has any commit on default branch; bootstrap if completely empty.
      String? seedSha;
      try {
        final defRef = await _requestJson(
          'GET',
          '/repos/$owner/$repo/git/ref/heads/$defaultBranch',
          token: token,
        );
        seedSha =
            (defRef['object'] as Map<String, dynamic>?)?['sha'] as String?;
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 409) rethrow;
      }

      if (seedSha == null) {
        onProgress?.call('Initializing GitHub Pages branch...');
        final initResp = await _requestJson(
          'PUT',
          '/repos/$owner/$repo/contents/.nojekyll',
          token: token,
          body: {
            'message': 'Initialize GitHub Pages branch',
            'content': '',
            'branch': targetBranch,
          },
        );
        final commitMap = initResp['commit'] as Map<String, dynamic>?;
        headCommitSha = commitMap?['sha'] as String?;
        branchExists = headCommitSha != null;
      } else {
        headCommitSha = seedSha;
        branchExists = false;
      }
    }

    onProgress?.call('Comparing files with live GitHub tree...');
    final remoteBlobs = <String, String>{};
    if (headCommitSha != null) {
      final commitJson = await _requestJson(
        'GET',
        '/repos/$owner/$repo/git/commits/$headCommitSha',
        token: token,
      );
      final treeSha =
          (commitJson['tree'] as Map<String, dynamic>?)?['sha'] as String?;
      if (treeSha != null && treeSha.isNotEmpty) {
        final treeJson = await _requestJson(
          'GET',
          '/repos/$owner/$repo/git/trees/$treeSha?recursive=1',
          token: token,
        );
        final entries = (treeJson['tree'] as List<dynamic>? ?? const []);
        for (final entry in entries.whereType<Map<String, dynamic>>()) {
          if (entry['type'] == 'blob' &&
              entry['path'] is String &&
              entry['sha'] is String) {
            remoteBlobs[entry['path'] as String] = entry['sha'] as String;
          }
        }
      }
    }

    final localBlobShas = <String, String>{};
    final addedPaths = <String>[];
    final modifiedPaths = <String>[];
    final unchangedPaths = <String>[];

    final sortedPaths = preparedFiles.keys.toList()..sort();
    for (final path in sortedPaths) {
      final bytes = preparedFiles[path]!;
      final localSha = IncrementalPublishHelper.computeGitBlobSha1(bytes);
      localBlobShas[path] = localSha;
      final remoteSha = remoteBlobs[path];
      if (remoteSha == null) {
        addedPaths.add(path);
      } else if (remoteSha == localSha) {
        unchangedPaths.add(path);
      } else {
        modifiedPaths.add(path);
      }
    }

    final deletedPaths =
        remoteBlobs.keys.where((p) => !preparedFiles.containsKey(p)).toList()
          ..sort();

    if (addedPaths.isEmpty &&
        modifiedPaths.isEmpty &&
        deletedPaths.isEmpty &&
        branchExists) {
      final pagesUrl = await _ensurePagesEnabled(
        owner: owner,
        repo: repo,
        branch: targetBranch,
        token: token,
        isUserRootSite: isUserRootSite,
      );
      final ready = await _waitForPages(
        owner: owner,
        repo: repo,
        token: token,
        commit: headCommitSha!,
        url: pagesUrl,
        onProgress: onProgress,
      );
      return CloudflarePublishResult(
        url: pagesUrl,
        verified: ready,
        providerId: 'github-pages',
        projectName: '$owner/$repo',
        environment: targetBranch,
        totalFiles: preparedFiles.length,
        uploadedFiles: 0,
        modifiedFiles: 0,
        unchangedFiles: unchangedPaths.length,
        deletedFiles: 0,
        message: !ready
            ? 'GitHub Pages deployment committed, awaiting public build verification.'
            : IncrementalPublishHelper.formatIncrementalSummary(
                hostLabel: 'GitHub Pages',
                added: 0,
                modified: 0,
                unchanged: unchangedPaths.length,
                deleted: 0,
              ),
      );
    }

    final pathsToUpload = [...addedPaths, ...modifiedPaths];
    final uploadedBlobShas = <String, String>{};
    for (var i = 0; i < pathsToUpload.length; i++) {
      final path = pathsToUpload[i];
      onProgress?.call(
        'Uploading changed files to GitHub (${i + 1} / ${pathsToUpload.length})...',
      );
      final blobResp = await _requestJson(
        'POST',
        '/repos/$owner/$repo/git/blobs',
        token: token,
        body: {
          'content': base64Encode(preparedFiles[path]!),
          'encoding': 'base64',
        },
      );
      final sha = blobResp['sha'] as String?;
      if (sha == null || sha.isEmpty) {
        throw ApiException('Failed to create blob for "$path" on GitHub.');
      }
      uploadedBlobShas[path] = sha;
    }

    onProgress?.call('Committing new site tree to GitHub...');
    final treeEntries = <Map<String, String>>[
      for (final path in sortedPaths)
        {
          'path': path,
          'mode': '100644',
          'type': 'blob',
          'sha': uploadedBlobShas[path] ?? remoteBlobs[path]!,
        },
    ];

    final newTreeResp = await _requestJson(
      'POST',
      '/repos/$owner/$repo/git/trees',
      token: token,
      body: {'tree': treeEntries},
    );
    final newTreeSha = newTreeResp['sha'] as String;

    final newCommitResp = await _requestJson(
      'POST',
      '/repos/$owner/$repo/git/commits',
      token: token,
      body: {
        'message': 'Publish site via Asan Studio',
        'tree': newTreeSha,
        if (headCommitSha != null) 'parents': [headCommitSha],
      },
    );
    final newCommitSha = newCommitResp['sha'] as String;

    if (branchExists) {
      await _requestJson(
        'PATCH',
        '/repos/$owner/$repo/git/refs/heads/$targetBranch',
        token: token,
        body: {'sha': newCommitSha, 'force': true},
      );
    } else {
      await _requestJson(
        'POST',
        '/repos/$owner/$repo/git/refs',
        token: token,
        body: {'ref': 'refs/heads/$targetBranch', 'sha': newCommitSha},
      );
    }

    onProgress?.call('Ensuring GitHub Pages is enabled...');
    final pagesUrl = await _ensurePagesEnabled(
      owner: owner,
      repo: repo,
      branch: targetBranch,
      token: token,
      isUserRootSite: isUserRootSite,
    );

    final ready = await _waitForPages(
      owner: owner,
      repo: repo,
      token: token,
      commit: newCommitSha,
      url: pagesUrl,
      onProgress: onProgress,
    );
    return CloudflarePublishResult(
      url: pagesUrl,
      verified: ready,
      providerId: 'github-pages',
      projectName: '$owner/$repo',
      environment: targetBranch,
      totalFiles: preparedFiles.length,
      uploadedFiles: addedPaths.length + modifiedPaths.length,
      modifiedFiles: modifiedPaths.length,
      unchangedFiles: unchangedPaths.length,
      deletedFiles: deletedPaths.length,
      message: !ready
          ? 'GitHub Pages deployment committed, awaiting public build verification.'
          : IncrementalPublishHelper.formatIncrementalSummary(
              hostLabel: 'GitHub Pages',
              added: addedPaths.length,
              modified: modifiedPaths.length,
              unchanged: unchangedPaths.length,
              deleted: deletedPaths.length,
            ),
    );
  }

  static bool _isSafeRepoRelPath(String rawPath) {
    final normalized = rawPath.replaceAll('\\', '/').trim();
    if (normalized.isEmpty || normalized.startsWith('/')) return false;
    final segments = normalized.split('/');
    for (final seg in segments) {
      if (seg.isEmpty || seg == '.' || seg == '..') return false;
    }
    return true;
  }

  /// Inspects remote repository/branch state and optionally compares against local files.
  Future<GitHubRepoSyncStatus> inspectRepoSyncStatus({
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'main',
    Map<String, Uint8List>? localFiles,
  }) async {
    final token = await _currentToken();
    final rawTarget = (repoNameOverride?.trim().isNotEmpty ?? false)
        ? repoNameOverride!.trim()
        : (_repoName ?? '');
    if (rawTarget.isEmpty && (_username == null || _username!.isEmpty)) {
      throw const ApiException('Connect your GitHub account first.');
    }
    final resolved = resolveTargetOwnerAndRepo(
      rawTarget,
      defaultOwner: (_username != null && _username!.isNotEmpty)
          ? _username!
          : (rawTarget.contains('/') ? rawTarget.split('/').first : ''),
      fallbackSlug: derivedRepoSlug,
    );
    if (resolved.owner.isEmpty) {
      throw const ApiException('Connect your GitHub account first.');
    }
    final owner = resolved.owner;
    final repo = resolved.repo;
    final fullName = '$owner/$repo';
    final targetBranch = branch.trim().isNotEmpty ? branch.trim() : 'main';
    final localPrepared = localFiles != null
        ? IncrementalPublishHelper.validateBuildFiles(localFiles)
        : const <String, Uint8List>{};

    Map<String, dynamic> repoMeta;
    try {
      repoMeta = await _requestJson('GET', '/repos/$fullName', token: token);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        return GitHubRepoSyncStatus(
          repoFullName: fullName,
          branch: targetBranch,
          repoExists: false,
          branchExists: false,
          htmlUrl: 'https://github.com/$fullName',
          localChangedCount: localPrepared.length,
        );
      }
      rethrow;
    }

    final isPrivate = repoMeta['private'] == true;
    final htmlUrl = (repoMeta['html_url'] as String?)?.trim().isNotEmpty == true
        ? (repoMeta['html_url'] as String).trim()
        : 'https://github.com/$fullName';

    String? headCommitSha;
    try {
      final refJson = await _requestJson(
        'GET',
        '/repos/$fullName/git/ref/heads/${Uri.encodeComponent(targetBranch)}',
        token: token,
      );
      headCommitSha =
          (refJson['object'] as Map<String, dynamic>?)?['sha'] as String?;
    } on ApiException catch (e) {
      if (e.statusCode != 404 && e.statusCode != 409) rethrow;
    }

    if (headCommitSha == null || headCommitSha.isEmpty) {
      return GitHubRepoSyncStatus(
        repoFullName: fullName,
        branch: targetBranch,
        repoExists: true,
        branchExists: false,
        isPrivate: isPrivate,
        htmlUrl: htmlUrl,
        localChangedCount: localPrepared.length,
      );
    }

    final commitJson = await _requestJson(
      'GET',
      '/repos/$fullName/git/commits/$headCommitSha',
      token: token,
    );
    final commitMessage = (commitJson['message'] as String?)?.trim();
    final authorMap = commitJson['author'];
    final committerMap = commitJson['committer'];
    final commitDate =
        (authorMap is Map ? authorMap['date'] as String? : null) ??
        (committerMap is Map ? committerMap['date'] as String? : null);
    final treeSha =
        (commitJson['tree'] as Map<String, dynamic>?)?['sha'] as String?;

    final remoteBlobs = <String, String>{};
    if (treeSha != null && treeSha.isNotEmpty) {
      final treeJson = await _requestJson(
        'GET',
        '/repos/$fullName/git/trees/$treeSha?recursive=1',
        token: token,
      );
      final entries = treeJson['tree'] as List<dynamic>? ?? const [];
      for (final entry in entries.whereType<Map<String, dynamic>>()) {
        if (entry['type'] == 'blob' &&
            entry['path'] is String &&
            entry['sha'] is String) {
          remoteBlobs[entry['path'] as String] = entry['sha'] as String;
        }
      }
    }

    final hasBackupContent =
        remoteBlobs.containsKey('backup/studio-content.json') ||
        remoteBlobs.containsKey('studio-content.json');
    String? remoteThemeId;
    var themeFileCount = 0;
    for (final path in remoteBlobs.keys) {
      if (path.startsWith('themes/')) {
        final rest = path.substring('themes/'.length);
        final slash = rest.indexOf('/');
        if (slash > 0) {
          remoteThemeId ??= rest.substring(0, slash);
          themeFileCount++;
        }
      }
    }
    if (themeFileCount == 0 && remoteBlobs.containsKey('theme.json')) {
      themeFileCount = remoteBlobs.keys
          .where(
            (p) => !p.startsWith('backup/') && p != 'asan-studio-backup.json',
          )
          .length;
    }

    var localChanged = 0;
    var localUnchanged = 0;
    if (localPrepared.isNotEmpty) {
      for (final entry in localPrepared.entries) {
        final localSha = IncrementalPublishHelper.computeGitBlobSha1(
          entry.value,
        );
        if (remoteBlobs[entry.key] == localSha) {
          localUnchanged++;
        } else {
          localChanged++;
        }
      }
    }

    return GitHubRepoSyncStatus(
      repoFullName: fullName,
      branch: targetBranch,
      repoExists: true,
      branchExists: true,
      isPrivate: isPrivate,
      htmlUrl: htmlUrl,
      headCommitSha: headCommitSha,
      lastCommitMessage: commitMessage,
      lastCommitDateIso: commitDate?.trim(),
      hasBackupContent: hasBackupContent,
      hasThemeFiles: themeFileCount > 0,
      remoteThemeId: remoteThemeId,
      remoteFileCount: remoteBlobs.length,
      localChangedCount: localChanged,
      localUnchangedCount: localUnchanged,
      remoteThemeFileCount: themeFileCount,
    );
  }

  /// Pulls theme source files and CMS data (`backup/studio-content.json`) from a GitHub repository branch.
  Future<GitHubPullResult> pullSourceAndData({
    required String repoFullName,
    String? branch,
    void Function(String message)? onProgress,
  }) async {
    final token = await _currentToken();
    final normalizedRepo = normalizeRepoReference(
      repoFullName,
      defaultOwner: _username,
    );
    onProgress?.call('Inspecting GitHub repository ($normalizedRepo)...');
    final repoMeta = await _requestJson(
      'GET',
      '/repos/$normalizedRepo',
      token: token,
    );
    final defaultBranch =
        (repoMeta['default_branch'] as String?)?.trim().isNotEmpty == true
        ? (repoMeta['default_branch'] as String).trim()
        : 'main';
    final targetBranch = (branch != null && branch.trim().isNotEmpty)
        ? branch.trim()
        : defaultBranch;

    final refJson = await _requestJson(
      'GET',
      '/repos/$normalizedRepo/git/ref/heads/${Uri.encodeComponent(targetBranch)}',
      token: token,
    );
    final commitSha =
        (refJson['object'] as Map<String, dynamic>?)?['sha'] as String? ?? '';
    if (commitSha.isEmpty) {
      throw ApiException(
        'Branch "$targetBranch" was not found in $normalizedRepo.',
      );
    }

    final commitJson = await _requestJson(
      'GET',
      '/repos/$normalizedRepo/git/commits/$commitSha',
      token: token,
    );
    final commitMessage = (commitJson['message'] as String?)?.trim();
    final treeSha =
        (commitJson['tree'] as Map<String, dynamic>?)?['sha'] as String?;
    if (treeSha == null || treeSha.isEmpty) {
      throw const ApiException('GitHub commit does not contain a valid tree.');
    }

    final treeJson = await _requestJson(
      'GET',
      '/repos/$normalizedRepo/git/trees/$treeSha?recursive=1',
      token: token,
    );
    final entries = (treeJson['tree'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .where((e) => e['type'] == 'blob')
        .toList();

    final hasThemesFolder = entries.any(
      (e) => (e['path'] as String? ?? '').startsWith('themes/'),
    );
    final hasRootThemeManifest = entries.any(
      (e) => (e['path'] as String? ?? '') == 'theme.json',
    );

    final targets = <({String path, String sha})>[];
    var totalBytes = 0;
    const maxSingleBytes = 15 * 1024 * 1024;
    const maxTotalBytes = 64 * 1024 * 1024;

    for (final entry in entries) {
      final path = (entry['path'] as String? ?? '').trim();
      final sha = (entry['sha'] as String? ?? '').trim();
      final size = (entry['size'] as num?)?.toInt() ?? 0;
      if (!_isSafeRepoRelPath(path) || sha.isEmpty) continue;
      if (path.startsWith('.git/') ||
          path.startsWith('node_modules/') ||
          path.startsWith('.dart_tool/')) {
        continue;
      }
      final isBackupFile =
          path == 'backup/studio-content.json' ||
          path == 'studio-content.json' ||
          path == 'asan-studio-backup.json';
      final isThemeFile =
          path.startsWith('themes/') ||
          (!hasThemesFolder &&
              hasRootThemeManifest &&
              !path.startsWith('backup/') &&
              path != '.gitkeep' &&
              path != '.nojekyll');
      if (!isBackupFile && !isThemeFile) continue;
      if (size > maxSingleBytes) continue;
      totalBytes += size;
      if (totalBytes > maxTotalBytes) {
        throw const ApiException(
          'Pulled repository data exceeds the 64 MiB safety limit.',
        );
      }
      targets.add((path: path, sha: sha));
    }

    if (targets.isEmpty) {
      throw ApiException(
        'No Asan Studio theme or backup data found in $normalizedRepo ($targetBranch).',
      );
    }

    final downloaded = <String, Uint8List>{};
    const batchSize = 6;
    for (var i = 0; i < targets.length; i += batchSize) {
      final end = (i + batchSize) > targets.length
          ? targets.length
          : (i + batchSize);
      final batch = targets.sublist(i, end);
      onProgress?.call(
        'Pulling files from GitHub ($end / ${targets.length})...',
      );
      await Future.wait(
        batch.map((item) async {
          final blob = await _requestJson(
            'GET',
            '/repos/$normalizedRepo/git/blobs/${item.sha}',
            token: token,
          );
          final encoding = (blob['encoding'] as String? ?? '').toLowerCase();
          final content = blob['content'] as String? ?? '';
          if (encoding == 'base64') {
            final cleanB64 = content.replaceAll(RegExp(r'\s+'), '');
            downloaded[item.path] = Uint8List.fromList(base64Decode(cleanB64));
          } else {
            downloaded[item.path] = Uint8List.fromList(utf8.encode(content));
          }
        }),
      );
    }

    Map<String, dynamic>? contentBundle;
    final contentBytes =
        downloaded['backup/studio-content.json'] ??
        downloaded['studio-content.json'];
    if (contentBytes != null && contentBytes.isNotEmpty) {
      final parsed = jsonDecode(utf8.decode(contentBytes));
      if (parsed is Map<String, dynamic>) {
        contentBundle = parsed;
      }
    }

    Map<String, dynamic>? backupManifest;
    final manifestBytes = downloaded['asan-studio-backup.json'];
    if (manifestBytes != null && manifestBytes.isNotEmpty) {
      final parsed = jsonDecode(utf8.decode(manifestBytes));
      if (parsed is Map<String, dynamic>) {
        backupManifest = parsed;
      }
    }

    final themeBundles = <String, Map<String, Uint8List>>{};
    if (hasThemesFolder) {
      downloaded.forEach((path, bytes) {
        if (!path.startsWith('themes/')) return;
        final remainder = path.substring('themes/'.length);
        final slash = remainder.indexOf('/');
        if (slash <= 0 || slash >= remainder.length - 1) return;
        final themeId = remainder.substring(0, slash).trim();
        final relPath = remainder.substring(slash + 1);
        if (themeId.isEmpty || relPath.isEmpty) return;
        themeBundles.putIfAbsent(
          themeId,
          () => <String, Uint8List>{},
        )[relPath] = bytes;
      });
    } else if (hasRootThemeManifest && downloaded['theme.json'] != null) {
      try {
        final parsed = jsonDecode(utf8.decode(downloaded['theme.json']!));
        if (parsed is Map<String, dynamic>) {
          final themeId = (parsed['id'] as String? ?? '').trim().toLowerCase();
          if (themeId.isNotEmpty) {
            final bundle = <String, Uint8List>{};
            downloaded.forEach((path, bytes) {
              if (!path.startsWith('backup/') &&
                  path != 'studio-content.json' &&
                  path != 'asan-studio-backup.json') {
                bundle[path] = bytes;
              }
            });
            if (bundle.isNotEmpty) {
              themeBundles[themeId] = bundle;
            }
          }
        }
      } catch (_) {}
    }

    final prefs = await SharedPreferences.getInstance();
    _repoName = normalizedRepo;
    await prefs.setString(_prefRepoKey, _repoName!);

    return GitHubPullResult(
      repoFullName: normalizedRepo,
      branch: targetBranch,
      commitSha: commitSha,
      commitMessage: commitMessage,
      contentBundle: contentBundle,
      backupManifest: backupManifest,
      themeBundles: themeBundles,
      pulledFileCount: downloaded.length,
    );
  }

  /// Incrementally pushes/updates theme source files and CMS data to a repository branch
  /// (default `main`) while preserving any existing unrelated files in that branch.
  Future<CloudflarePublishResult> backupSourceAndData({
    required Map<String, Uint8List> files,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'main',
    String commitMessage = 'Back up theme source & CMS data via Asan Studio',
    String? pruneThemePrefix,
    Set<String>? protectedRepoPaths,
    void Function(String message)? onProgress,
  }) async {
    final token = await _currentToken();
    if (token == null || token.isEmpty) {
      throw const ApiException('Connect your GitHub account first.');
    }
    if (_username == null || _username!.isEmpty) {
      await _fetchUserAndRepos(token);
    }
    final selectedBackupRepo = (repoNameOverride?.trim().isNotEmpty ?? false)
        ? repoNameOverride!.trim()
        : _backupRepoName;
    if (selectedBackupRepo == null || selectedBackupRepo.trim().isEmpty) {
      throw const ApiException(
        'Choose a private GitHub backup repository with write access first.',
      );
    }
    final resolved = resolveTargetOwnerAndRepo(
      selectedBackupRepo,
      defaultOwner: _username!,
      fallbackSlug: derivedRepoSlug,
    );
    final owner = resolved.owner;
    final repo = resolved.repo;
    final targetBranch = branch.trim().isNotEmpty ? branch.trim() : 'main';

    final fullName = '$owner/$repo';

    final preparedFiles = IncrementalPublishHelper.validateBuildFiles(files);
    if (preparedFiles.isEmpty) {
      throw const ApiException('No theme or backup files to upload.');
    }

    onProgress?.call(
      'Checking private GitHub backup repository ($fullName)...',
    );
    final repoSummary = await verifyPrivateWritableRepository(fullName);
    _backupRepoName = fullName;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefBackupRepoKey, fullName);

    final defaultBranch = repoSummary.defaultBranch;
    String? headCommitSha;
    var branchExists = true;
    try {
      final refJson = await _requestJson(
        'GET',
        '/repos/$owner/$repo/git/ref/heads/$targetBranch',
        token: token,
      );
      headCommitSha =
          (refJson['object'] as Map<String, dynamic>?)?['sha'] as String?;
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 409) {
        branchExists = false;
      } else {
        rethrow;
      }
    }

    if (!branchExists || headCommitSha == null) {
      String? seedSha;
      try {
        final defRef = await _requestJson(
          'GET',
          '/repos/$owner/$repo/git/ref/heads/$defaultBranch',
          token: token,
        );
        seedSha =
            (defRef['object'] as Map<String, dynamic>?)?['sha'] as String?;
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 409) rethrow;
      }

      if (seedSha == null) {
        onProgress?.call('Initializing GitHub backup branch...');
        final initResp = await _requestBackupMutation(
          fullName,
          'PUT',
          '/repos/$owner/$repo/contents/.gitkeep',
          token: token,
          body: {
            'message': 'Initialize Asan Studio repository branch',
            'content': '',
            'branch': targetBranch,
          },
        );
        final commitMap = initResp['commit'] as Map<String, dynamic>?;
        headCommitSha = commitMap?['sha'] as String?;
        branchExists = headCommitSha != null;
      } else {
        headCommitSha = seedSha;
        branchExists = false;
      }
    }

    final remoteBlobs = <String, String>{};
    if (headCommitSha != null) {
      final commitJson = await _requestJson(
        'GET',
        '/repos/$owner/$repo/git/commits/$headCommitSha',
        token: token,
      );
      final treeSha =
          (commitJson['tree'] as Map<String, dynamic>?)?['sha'] as String?;
      if (treeSha != null && treeSha.isNotEmpty) {
        final treeJson = await _requestJson(
          'GET',
          '/repos/$owner/$repo/git/trees/$treeSha?recursive=1',
          token: token,
        );
        final entries = (treeJson['tree'] as List<dynamic>? ?? const []);
        for (final entry in entries.whereType<Map<String, dynamic>>()) {
          if (entry['type'] == 'blob' &&
              entry['path'] is String &&
              entry['sha'] is String) {
            remoteBlobs[entry['path'] as String] = entry['sha'] as String;
          }
        }
      }
    }

    final addedPaths = <String>[];
    final modifiedPaths = <String>[];
    final unchangedPaths = <String>[];
    final sortedNewPaths = preparedFiles.keys.toList()..sort();

    for (final path in sortedNewPaths) {
      final localSha = IncrementalPublishHelper.computeGitBlobSha1(
        preparedFiles[path]!,
      );
      final remoteSha = remoteBlobs[path];
      if (remoteSha == null) {
        addedPaths.add(path);
      } else if (remoteSha == localSha) {
        unchangedPaths.add(path);
      } else {
        modifiedPaths.add(path);
      }
    }

    final normalizedPrunePrefix =
        (pruneThemePrefix != null && pruneThemePrefix.trim().isNotEmpty)
        ? '${pruneThemePrefix.trim().replaceAll(RegExp(r'^/+|/+$'), '')}/'
        : null;
    final deletedPaths = normalizedPrunePrefix == null
        ? const <String>[]
        : (remoteBlobs.keys
              .where(
                (p) =>
                    p.startsWith(normalizedPrunePrefix) &&
                    !preparedFiles.containsKey(p),
              )
              .toList()
            ..sort());

    // Fail closed when backup paths overlap protected theme source files
    // in the same repository: never overwrite or prune a source file.
    // Identical-content overlaps are not in modifiedPaths/deletedPaths and
    // therefore stay untouched.
    if (protectedRepoPaths != null && protectedRepoPaths.isNotEmpty) {
      final collisions = <String>[
        for (final path in modifiedPaths)
          if (protectedRepoPaths.contains(path)) path,
        for (final path in deletedPaths)
          if (protectedRepoPaths.contains(path)) path,
      ]..sort();
      if (collisions.isNotEmpty) {
        final shown = collisions.take(5).join(', ');
        final suffix = collisions.length > 5 ? ', …' : '';
        throw ApiException(
          'Refusing to overwrite theme source files in backup repository '
          '"$fullName" at: $shown$suffix. Backup paths overlap the theme '
          'source in this repository; choose a different private backup '
          'repository, or publish the theme source from a layout that '
          'stays separate from the backup paths.',
        );
      }
    }

    final repoTreeUrl = 'https://github.com/$owner/$repo/tree/$targetBranch';
    final pathsToUpload = [...addedPaths, ...modifiedPaths];
    if (pathsToUpload.isEmpty && deletedPaths.isEmpty && branchExists) {
      return CloudflarePublishResult(
        url: repoTreeUrl,
        verified: true,
        providerId: 'github-backup',
        projectName: '$owner/$repo',
        environment: targetBranch,
        totalFiles: preparedFiles.length,
        uploadedFiles: 0,
        modifiedFiles: 0,
        unchangedFiles: unchangedPaths.length,
        deletedFiles: 0,
        message: 'GitHub repository is already up to date ($owner/$repo).',
      );
    }

    final uploadedBlobShas = <String, String>{};
    for (var i = 0; i < pathsToUpload.length; i++) {
      final path = pathsToUpload[i];
      onProgress?.call(
        'Pushing changes to GitHub (${i + 1} / ${pathsToUpload.length})...',
      );
      final blobResp = await _requestBackupMutation(
        fullName,
        'POST',
        '/repos/$owner/$repo/git/blobs',
        token: token,
        body: {
          'content': base64Encode(preparedFiles[path]!),
          'encoding': 'base64',
        },
      );
      final sha = blobResp['sha'] as String?;
      if (sha == null || sha.isEmpty) {
        throw ApiException('Failed to create blob for "$path" on GitHub.');
      }
      uploadedBlobShas[path] = sha;
    }

    final preservedRemotePaths = remoteBlobs.keys.where((p) {
      if (normalizedPrunePrefix != null &&
          p.startsWith(normalizedPrunePrefix) &&
          !preparedFiles.containsKey(p)) {
        return false;
      }
      return true;
    });
    final mergedPaths = <String>{
      ...preservedRemotePaths,
      ...sortedNewPaths,
    }.toList()..sort();
    final treeEntries = <Map<String, String>>[
      for (final path in mergedPaths)
        {
          'path': path,
          'mode': '100644',
          'type': 'blob',
          'sha': uploadedBlobShas[path] ?? remoteBlobs[path]!,
        },
    ];

    final newTreeResp = await _requestBackupMutation(
      fullName,
      'POST',
      '/repos/$owner/$repo/git/trees',
      token: token,
      body: {'tree': treeEntries},
    );
    final newTreeSha = newTreeResp['sha'] as String;

    final effectiveMsg = commitMessage.trim().isNotEmpty
        ? commitMessage.trim()
        : 'Update theme source & site data via Asan Studio';
    final newCommitResp = await _requestBackupMutation(
      fullName,
      'POST',
      '/repos/$owner/$repo/git/commits',
      token: token,
      body: {
        'message': effectiveMsg,
        'tree': newTreeSha,
        if (headCommitSha != null) 'parents': [headCommitSha],
      },
    );
    final newCommitSha = newCommitResp['sha'] as String;

    if (branchExists) {
      await _requestBackupMutation(
        fullName,
        'PATCH',
        '/repos/$owner/$repo/git/refs/heads/$targetBranch',
        token: token,
        body: {'sha': newCommitSha, 'force': true},
      );
    } else {
      await _requestBackupMutation(
        fullName,
        'POST',
        '/repos/$owner/$repo/git/refs',
        token: token,
        body: {'ref': 'refs/heads/$targetBranch', 'sha': newCommitSha},
      );
    }

    return CloudflarePublishResult(
      url: repoTreeUrl,
      verified: true,
      providerId: 'github-backup',
      projectName: '$owner/$repo',
      environment: targetBranch,
      totalFiles: preparedFiles.length,
      uploadedFiles: pathsToUpload.length,
      modifiedFiles: modifiedPaths.length,
      unchangedFiles: unchangedPaths.length,
      deletedFiles: deletedPaths.length,
      message:
          'Pushed ${pathsToUpload.length} file(s) to $owner/$repo ($targetBranch).',
    );
  }

  Future<Map<String, dynamic>> _createRepositoryOnHost({
    required String owner,
    required String repo,
    required String token,
    required String description,
    bool isPrivate = false,
  }) async {
    final isPersonal =
        _username != null && owner.toLowerCase() == _username!.toLowerCase();
    final path = isPersonal
        ? '/user/repos'
        : '/orgs/${Uri.encodeComponent(owner)}/repos';
    return _requestJson(
      'POST',
      path,
      token: token,
      body: {
        'name': repo,
        'private': isPrivate,
        'auto_init': false,
        'description': description,
      },
    );
  }

  Future<String> _ensurePagesEnabled({
    required String owner,
    required String repo,
    required String branch,
    required String token,
    required bool isUserRootSite,
  }) async {
    final fallbackUrl = isUserRootSite
        ? 'https://$owner.github.io/'
        : 'https://$owner.github.io/$repo/';
    final path = '/repos/$owner/$repo/pages';
    final source = {
      'source': {'branch': branch, 'path': '/'},
    };

    Map<String, dynamic> info;
    try {
      info = await _requestJson('GET', path, token: token);
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
      info = await _requestJson('POST', path, token: token, body: source);
      final url = info['html_url'] as String?;
      return url != null && url.startsWith('https://') ? url : fallbackUrl;
    }
    final currentSource = info['source'] as Map<String, dynamic>?;
    if (currentSource?['branch'] != branch || currentSource?['path'] != '/') {
      await _send('PUT', path, token: token, body: source);
    }
    final url = info['html_url'] as String?;
    return url != null && url.startsWith('https://') ? url : fallbackUrl;
  }

  Future<bool> _waitForPages({
    required String owner,
    required String repo,
    required String token,
    required String commit,
    required String url,
    void Function(String message)? onProgress,
  }) async {
    onProgress?.call('Checking GitHub Pages build status...');
    for (var attempt = 0; attempt < 5; attempt++) {
      Map<String, dynamic>? build;
      try {
        build = await _requestJson(
          'GET',
          '/repos/$owner/$repo/pages/builds/latest',
          token: token,
        );
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
      if (build != null && build['commit'] == commit) {
        if (build['status'] == 'errored') {
          final error = build['error'];
          final detail = error is Map ? error['message'] : null;
          throw ApiException(
            detail is String && detail.isNotEmpty
                ? 'GitHub Pages build failed: $detail'
                : 'GitHub Pages build failed.',
          );
        }
        if (build['status'] == 'built') {
          try {
            // Never send the GitHub API token to the website.
            final response = await _http
                .head(Uri.parse(url))
                .timeout(const Duration(seconds: 8));
            return response.statusCode >= 200 && response.statusCode < 300;
          } on Exception {
            return false;
          }
        }
      }
      if (attempt < 4) await Future<void>.delayed(const Duration(seconds: 2));
    }
    return false;
  }

  Future<Map<String, dynamic>> _requestJson(
    String method,
    String path, {
    String? token,
    Object? body,
  }) async {
    final response = await _send(method, path, token: token, body: body);
    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is Map<String, dynamic>) return decoded;
    } on FormatException {
      // A decoder error includes untrusted response text.
    }
    throw const ApiException('Invalid GitHub API response format.');
  }

  Future<List<dynamic>> _requestList(
    String method,
    String path, {
    String? token,
  }) async {
    final response = await _send(method, path, token: token);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is List<dynamic>) return decoded;
    throw const ApiException('Invalid GitHub list response format.');
  }

  Future<http.Response> _send(
    String method,
    String path, {
    String? token,
    Object? body,
  }) async {
    final headers = <String, String>{
      'Accept': 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
    };
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      method,
      Uri.parse('$_apiRoot$path'),
      abortTrigger: abort.future,
    )..headers.addAll(headers);
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    var timedOut = false;
    StreamSubscription<List<int>>? reader;
    Completer<Uint8List>? bodyResult;
    Future<http.Response> readResponse() async {
      final streamed = await _http.send(request);
      if (timedOut) {
        // An injected client (or a native connection still opening) can
        // return headers after the deadline. Drop its unread body.
        await streamed.stream.listen(null).cancel();
        throw TimeoutException('GitHub request timed out.');
      }
      final result = Completer<Uint8List>();
      bodyResult = result;
      final bytes = BytesBuilder(copy: false);
      reader = streamed.stream.listen(
        bytes.add,
        onError: (Object error, StackTrace trace) {
          if (!result.isCompleted) result.completeError(error, trace);
        },
        onDone: () {
          if (!result.isCompleted) result.complete(bytes.takeBytes());
        },
        cancelOnError: true,
      );
      try {
        final data = await result.future;
        if (timedOut) throw TimeoutException('GitHub request timed out.');
        return http.Response.bytes(
          data,
          streamed.statusCode,
          request: streamed.request,
          headers: streamed.headers,
          isRedirect: streamed.isRedirect,
          persistentConnection: streamed.persistentConnection,
          reasonPhrase: streamed.reasonPhrase,
        );
      } finally {
        // Done/error already terminates the subscription. A timeout cancels
        // it explicitly and completes the result below.
        reader = null;
        bodyResult = null;
      }
    }

    try {
      // The caller deadline covers headers and body. A timeout also signals
      // Abortable-capable clients and cancels the response reader. Native
      // DNS/openUrl can still be pending in the OS until openUrl returns.
      // Never automatically replay an ambiguous failure.
      response = await readResponse().timeout(
        const Duration(minutes: 2),
        onTimeout: () {
          timedOut = true;
          abort.complete();
          final activeReader = reader;
          if (activeReader != null) {
            unawaited(activeReader.cancel().catchError((Object _) {}));
          }
          final activeBody = bodyResult;
          if (activeBody != null && !activeBody.isCompleted) {
            activeBody.completeError(
              TimeoutException('GitHub request timed out.'),
            );
          }
          throw TimeoutException('GitHub request timed out.');
        },
      );
    } on TimeoutException {
      throw const GitHubRequestException(
        GitHubRequestFailure.timeout,
        'GitHub request timed out.',
      );
    } on ApiException {
      // Keep the token destination guard's refusal (never bypass it).
      rethrow;
    } on Exception catch (error) {
      // Native IOClient normally wraps DNS failures in ClientException, but
      // TLS/stream failures may use different platform exception classes.
      final message =
          (error is http.ClientException ? error.message : error.toString())
              .toLowerCase();
      final dns =
          message.contains('failed host lookup') ||
          message.contains('no address associated with hostname') ||
          message.contains('temporary failure in name resolution');
      throw GitHubRequestException(
        dns ? GitHubRequestFailure.dns : GitHubRequestFailure.connection,
        dns ? 'GitHub name lookup failed.' : 'GitHub connection failed.',
      );
    } finally {
      // On normal completion the HTTP client has already consumed the body.
      // Completing the trigger also releases its callbacks.
      if (!abort.isCompleted) abort.complete();
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? serverMsg;
      try {
        final parsed = jsonDecode(utf8.decode(response.bodyBytes));
        if (parsed is Map<String, dynamic> && parsed['message'] is String) {
          serverMsg = parsed['message'] as String;
        }
      } catch (_) {}
      // Publication mutations retain their established error semantics.
      // The read-only repository requests below must not expose server text.
      if (method != 'GET') {
        throw ApiException(
          serverMsg != null
              ? 'GitHub error (${response.statusCode}): $serverMsg'
              : 'GitHub request failed (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
      final lower = serverMsg?.toLowerCase() ?? '';
      final status = response.statusCode;
      final rateLimited =
          status == 429 ||
          (status == 403 &&
              (lower.contains('rate limit') ||
                  response.headers['x-ratelimit-remaining'] == '0' ||
                  response.headers.containsKey('retry-after')));
      // Preserve approval/rate-limit semantics used by repository access
      // discovery, not arbitrary provider response text in the UI.
      final pendingApproval =
          status == 403 &&
          (lower.contains('pending approval') ||
              lower.contains('awaiting approval') ||
              lower.contains('approval is required'));
      throw GitHubRequestException(
        GitHubRequestFailure.http,
        rateLimited
            ? 'GitHub rate limit reached.'
            : pendingApproval
            ? 'GitHub repository access is pending approval.'
            : status == 403 && lower.contains('resource not accessible')
            ? 'Resource not accessible on GitHub.'
            : 'GitHub request failed (HTTP $status).',
        statusCode: status,
        rateLimited: rateLimited,
      );
    }
    return response;
  }
}
