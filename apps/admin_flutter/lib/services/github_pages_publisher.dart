import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'host_secret_store.dart';
import 'incremental_publish.dart';

class GitHubPagesStatus {
  final bool connected;
  final String? username;
  final String? repoName;
  final String branch;
  final List<String> repositories;

  const GitHubPagesStatus({
    required this.connected,
    this.username,
    this.repoName,
    this.branch = 'gh-pages',
    this.repositories = const [],
  });
}

class GitHubPagesPublisher {
  static const _apiRoot = 'https://api.github.com';
  static const _tokenKey = 'github.pages.token';
  static const _prefRepoKey = 'studio-github-repo-v1';
  static const _prefBranchKey = 'studio-github-branch-v1';
  static const _prefUserKey = 'studio-github-user-v1';

  final http.Client _http;
  final HostSecretStore _secrets;

  String? _cachedToken;
  String? _username;
  String? _repoName;
  String _branch = 'gh-pages';
  List<String> _repositories = const [];

  GitHubPagesPublisher({
    http.Client? httpClient,
    HostSecretStore? secretStore,
  }) : _http = httpClient ?? http.Client(),
       _secrets = secretStore ?? PlatformHostSecretStore();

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

  Future<GitHubPagesStatus> loadStatus() async {
    final prefs = await SharedPreferences.getInstance();
    _repoName = prefs.getString(_prefRepoKey);
    _branch = prefs.getString(_prefBranchKey) ?? 'gh-pages';
    _cachedToken = await _secrets.readSecret(_tokenKey);
    if (_cachedToken == null || _cachedToken!.isEmpty) {
      _username = null;
      _repositories = const [];
      return GitHubPagesStatus(
        connected: false,
        repoName: _repoName,
        branch: _branch,
      );
    }
    _username = prefs.getString(_prefUserKey);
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
    );
  }

  Future<GitHubPagesStatus> connect({
    required String token,
    String? repoName,
    String? branch,
  }) async {
    final cleanToken = token.trim();
    if (cleanToken.isEmpty) {
      throw const ApiException('لطفاً توکن دسترسی GitHub را وارد کنید.');
    }
    await _fetchUserAndRepos(cleanToken);
    await _secrets.writeSecret(_tokenKey, cleanToken);
    _cachedToken = cleanToken;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefUserKey, _username!);
    if (repoName != null && repoName.trim().isNotEmpty) {
      _repoName = normalizeRepoName(repoName, username: _username);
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
    );
  }

  Future<void> disconnect() async {
    _cachedToken = null;
    _username = null;
    _repositories = const [];
    await _secrets.deleteSecret(_tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefUserKey);
  }

  Future<void> _fetchUserAndRepos(String token) async {
    final userJson = await _requestJson('GET', '/user', token: token);
    final login = userJson['login'];
    if (login is! String || login.isEmpty) {
      throw const ApiException('حساب کاربری GitHub تأیید نشد.');
    }
    _username = login;
    try {
      final reposList = await _requestList(
        'GET',
        '/user/repos?per_page=100&sort=updated&affiliation=owner',
        token: token,
      );
      _repositories = reposList
          .whereType<Map<String, dynamic>>()
          .map((item) => item['name'])
          .whereType<String>()
          .toList();
    } catch (_) {
      _repositories = const [];
    }
  }

  Future<CloudflarePublishResult> publish({
    required Map<String, Uint8List> rawFiles,
    required String derivedRepoSlug,
    String? repoNameOverride,
    String branch = 'gh-pages',
    void Function(String message)? onProgress,
  }) async {
    final token = _cachedToken ?? await _secrets.readSecret(_tokenKey);
    if (token == null || token.isEmpty) {
      throw const ApiException('ابتدا حساب GitHub خود را متصل کنید.');
    }
    if (_username == null || _username!.isEmpty) {
      await _fetchUserAndRepos(token);
    }
    final owner = _username!;
    final repo = normalizeRepoName(
      (repoNameOverride?.trim().isNotEmpty ?? false)
          ? repoNameOverride!
          : (_repoName?.isNotEmpty == true ? _repoName! : derivedRepoSlug),
      username: owner,
    );
    final targetBranch = branch.trim().isNotEmpty ? branch.trim() : 'gh-pages';

    final prefs = await SharedPreferences.getInstance();
    _repoName = repo;
    _branch = targetBranch;
    await prefs.setString(_prefRepoKey, repo);
    await prefs.setString(_prefBranchKey, targetBranch);

    final sanitized = IncrementalPublishHelper.validateBuildFiles(rawFiles);
    final isUserRootSite = repo.toLowerCase() == '${owner.toLowerCase()}.github.io';
    final preparedFiles = <String, Uint8List>{
      ...(isUserRootSite
          ? sanitized
          : IncrementalPublishHelper.rewriteSubpathLinks(sanitized, '/$repo')),
      '.nojekyll': Uint8List(0),
    };

    onProgress?.call('در حال بررسی مخزن GitHub ($owner/$repo)...');
    Map<String, dynamic>? repoMeta;
    try {
      repoMeta = await _requestJson('GET', '/repos/$owner/$repo', token: token);
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      onProgress?.call('در حال ساخت مخزن جدید «$repo» در GitHub...');
      repoMeta = await _requestJson(
        'POST',
        '/user/repos',
        token: token,
        body: {
          'name': repo,
          'private': false,
          'auto_init': false,
          'description': 'Static site published by Asan Studio',
        },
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
      headCommitSha = (refJson['object'] as Map<String, dynamic>?)?['sha'] as String?;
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
        seedSha = (defRef['object'] as Map<String, dynamic>?)?['sha'] as String?;
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 409) rethrow;
      }

      if (seedSha == null) {
        onProgress?.call('در حال مقداردهی اولیهٔ شاخهٔ انتشار در GitHub...');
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

    onProgress?.call('در حال مقایسهٔ فایل‌ها با نسخهٔ فعلی روی GitHub...');
    final remoteBlobs = <String, String>{};
    if (headCommitSha != null) {
      final commitJson = await _requestJson(
        'GET',
        '/repos/$owner/$repo/git/commits/$headCommitSha',
        token: token,
      );
      final treeSha = (commitJson['tree'] as Map<String, dynamic>?)?['sha'] as String?;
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

    final deletedPaths = remoteBlobs.keys
        .where((p) => !preparedFiles.containsKey(p))
        .toList()
      ..sort();

    if (addedPaths.isEmpty && modifiedPaths.isEmpty && deletedPaths.isEmpty && branchExists) {
      final pagesUrl = await _ensurePagesEnabled(
        owner: owner,
        repo: repo,
        branch: targetBranch,
        token: token,
        isUserRootSite: isUserRootSite,
      );
      final ready = await _waitForPages(
        owner: owner, repo: repo, token: token,
        commit: headCommitSha!, url: pagesUrl, onProgress: onProgress,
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
            ? 'انتشار GitHub Pages ثبت شد، اما دسترسی عمومی به نسخهٔ جدید هنوز تأیید نشده است.'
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
        'بارگذاری فایل‌های تغییریافته در GitHub (${i + 1} از ${pathsToUpload.length})...',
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
        throw ApiException('ثبت فایل «$path» در GitHub ناموفق بود.');
      }
      uploadedBlobShas[path] = sha;
    }

    onProgress?.call('در حال ثبت نسخهٔ جدید و حذف فایل‌های قدیمی در GitHub...');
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

    onProgress?.call('در حال اطمینان از فعال‌بودن GitHub Pages...');
    final pagesUrl = await _ensurePagesEnabled(
      owner: owner,
      repo: repo,
      branch: targetBranch,
      token: token,
      isUserRootSite: isUserRootSite,
    );

    final ready = await _waitForPages(
      owner: owner, repo: repo, token: token,
      commit: newCommitSha, url: pagesUrl, onProgress: onProgress,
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
            ? 'انتشار GitHub Pages ثبت شد، اما دسترسی عمومی به نسخهٔ جدید هنوز تأیید نشده است.'
            : IncrementalPublishHelper.formatIncrementalSummary(
        hostLabel: 'GitHub Pages',
        added: addedPaths.length,
        modified: modifiedPaths.length,
        unchanged: unchangedPaths.length,
        deleted: deletedPaths.length,
      ),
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
    final source = {'source': {'branch': branch, 'path': '/'}};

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
    onProgress?.call('در حال بررسی ساخت نسخهٔ جدید در GitHub Pages...');
    for (var attempt = 0; attempt < 5; attempt++) {
      Map<String, dynamic>? build;
      try {
        build = await _requestJson(
          'GET', '/repos/$owner/$repo/pages/builds/latest', token: token,
        );
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }
      if (build != null && build['commit'] == commit) {
        if (build['status'] == 'errored') {
          final error = build['error'];
          final detail = error is Map ? error['message'] : null;
          throw ApiException(detail is String && detail.isNotEmpty
              ? 'ساخت GitHub Pages ناموفق بود. $detail'
              : 'ساخت GitHub Pages ناموفق بود.');
        }
        if (build['status'] == 'built') {
          try {
            // Never send the GitHub API token to the website.
            final response = await _http.head(Uri.parse(url))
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
    required String token,
    Object? body,
  }) async {
    final response = await _send(method, path, token: token, body: body);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map<String, dynamic>) return decoded;
    throw const ApiException('پاسخ GitHub قالب معتبری ندارد.');
  }

  Future<List<dynamic>> _requestList(
    String method,
    String path, {
    required String token,
  }) async {
    final response = await _send(method, path, token: token);
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is List<dynamic>) return decoded;
    throw const ApiException('پاسخ فهرست GitHub قالب معتبری ندارد.');
  }

  Future<http.Response> _send(
    String method,
    String path, {
    required String token,
    Object? body,
  }) async {
    final request = http.Request(method, Uri.parse('$_apiRoot$path'))
      ..headers.addAll({
        'Authorization': 'Bearer $token',
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
      });
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final streamed = await _http.send(request).timeout(const Duration(minutes: 2));
    final response = await http.Response.fromStream(streamed);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? serverMsg;
      try {
        final parsed = jsonDecode(utf8.decode(response.bodyBytes));
        if (parsed is Map<String, dynamic> && parsed['message'] is String) {
          serverMsg = parsed['message'] as String;
        }
      } catch (_) {}
      throw ApiException(
        serverMsg != null
            ? 'خطای GitHub (${response.statusCode}): $serverMsg'
            : 'درخواست GitHub ناموفق بود (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    return response;
  }
}
