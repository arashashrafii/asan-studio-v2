import 'dart:convert';
import 'dart:typed_data';
import 'package:blake3_dart/blake3_dart.dart' show blake3Hex;
import 'package:http/http.dart' as http;
import '../models/content_v2.dart';
import '../models/theme_config.dart';
import 'api_client.dart';
import 'host_secret_store.dart';
import 'local_hugo_engine.dart';
import 'offline_store.dart';
import 'pure_dart_zip.dart';
import 'svg_rasterizer.dart';

class AiStatus {
  final bool available;
  final String model;
  final bool cloudflareFallbackAvailable;
  final bool githubFallbackAvailable;

  const AiStatus({
    required this.available,
    required this.model,
    required this.cloudflareFallbackAvailable,
    required this.githubFallbackAvailable,
  });

  factory AiStatus.fromJson(Map<String, dynamic> json) {
    final fb = (json['fallbackPublish'] as Map<String, dynamic>?) ?? const {};
    return AiStatus(
      available: json['available'] as bool? ?? false,
      model: json['model'] as String? ?? 'gemini-4-hydrogen',
      cloudflareFallbackAvailable: fb['cloudflare'] as bool? ?? false,
      githubFallbackAvailable: fb['github'] as bool? ?? false,
    );
  }
}

class AiChatMessage {
  final String role; // 'user' | 'assistant'
  final String content;

  const AiChatMessage({required this.role, required this.content});

  Map<String, dynamic> toJson() => {'role': role, 'content': content};
}

class AiChatResponse {
  final String reply;
  final String? suggestedText;
  final String? imagePrompt;
  final String? suggestedPrompt;
  final bool? readyToBuild;
  final List<String> steps;

  const AiChatResponse({
    required this.reply,
    this.suggestedText,
    this.imagePrompt,
    this.suggestedPrompt,
    this.readyToBuild,
    this.steps = const [],
  });

  factory AiChatResponse.fromJson(Map<String, dynamic> json) => AiChatResponse(
        reply: json['reply'] as String? ?? '',
        suggestedText: (json['suggestedText'] as String?)?.trim(),
        imagePrompt: (json['imagePrompt'] as String?)?.trim(),
        suggestedPrompt: (json['suggestedPrompt'] as String?)?.trim(),
        readyToBuild: json['readyToBuild'] as bool?,
        steps: (json['steps'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

class AiGeneratedImageResult {
  final String svg;
  final String alt;
  final String title;
  final Uint8List? pngBytes;

  const AiGeneratedImageResult({
    required this.svg,
    required this.alt,
    required this.title,
    this.pngBytes,
  });
}

class AiGeneratedThemeResult {
  final InstalledTheme theme;
  final Map<String, String> files;

  const AiGeneratedThemeResult({required this.theme, required this.files});
}

class AiGeneratedPageSection {
  final String kind; // 'heading' | 'paragraph' | 'image' | 'collectionView'
  final String heading;
  final String body;
  final String imagePrompt;
  final String imageAlt;
  final String collectionSlug;

  const AiGeneratedPageSection({
    required this.kind,
    this.heading = '',
    this.body = '',
    this.imagePrompt = '',
    this.imageAlt = '',
    this.collectionSlug = '',
  });

  factory AiGeneratedPageSection.fromJson(Map<String, dynamic> json) =>
      AiGeneratedPageSection(
        kind: (json['kind'] as String? ?? 'paragraph').trim(),
        heading: (json['heading'] as String? ?? '').trim(),
        body: (json['body'] as String? ?? '').trim(),
        imagePrompt: (json['imagePrompt'] as String? ?? '').trim(),
        imageAlt: (json['imageAlt'] as String? ?? '').trim(),
        collectionSlug: (json['collectionSlug'] as String? ?? '').trim(),
      );
}

class AiGeneratedPageResult {
  final String title;
  final String slug;
  final String seoDescription;
  final bool published;
  final List<AiGeneratedPageSection> sections;

  const AiGeneratedPageResult({
    required this.title,
    required this.slug,
    required this.seoDescription,
    required this.published,
    required this.sections,
  });

  factory AiGeneratedPageResult.fromJson(Map<String, dynamic> json) =>
      AiGeneratedPageResult(
        title: (json['title'] as String? ?? 'New Page').trim(),
        slug: (json['slug'] as String? ?? 'new-page').trim(),
        seoDescription: (json['seoDescription'] as String? ?? '').trim(),
        published: json['published'] as bool? ?? true,
        sections: (json['sections'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AiGeneratedPageSection.fromJson)
            .toList(),
      );
}

class AiGeneratedCollectionItem {
  final String title;
  final String slug;
  final String description;
  final String body;
  final String date;
  final List<String> tags;
  final String imagePrompt;
  final bool published;

  const AiGeneratedCollectionItem({
    required this.title,
    required this.slug,
    required this.description,
    required this.body,
    required this.date,
    required this.tags,
    required this.imagePrompt,
    required this.published,
  });

  factory AiGeneratedCollectionItem.fromJson(Map<String, dynamic> json) =>
      AiGeneratedCollectionItem(
        title: (json['title'] as String? ?? '').trim(),
        slug: (json['slug'] as String? ?? '').trim(),
        description: (json['description'] as String? ?? '').trim(),
        body: (json['body'] as String? ?? '').trim(),
        date: (json['date'] as String? ?? '').trim(),
        tags: (json['tags'] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        imagePrompt: (json['imagePrompt'] as String? ?? '').trim(),
        published: json['published'] as bool? ?? true,
      );
}

class AiGeneratedCollectionDef {
  final String name;
  final String slug;
  final String kind;
  final String listLayout;
  final List<String> tags;
  final List<AiGeneratedCollectionItem> items;

  const AiGeneratedCollectionDef({
    required this.name,
    required this.slug,
    required this.kind,
    required this.listLayout,
    required this.tags,
    required this.items,
  });

  factory AiGeneratedCollectionDef.fromJson(Map<String, dynamic> json) =>
      AiGeneratedCollectionDef(
        name: (json['name'] as String? ?? '').trim(),
        slug: (json['slug'] as String? ?? '').trim(),
        kind: (json['kind'] as String? ?? 'content').trim(),
        listLayout: (json['listLayout'] as String? ?? 'grid').trim(),
        tags: (json['tags'] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        items: (json['items'] as List<dynamic>? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(AiGeneratedCollectionItem.fromJson)
            .toList(),
      );
}

const _geminiApiKeySecretKey = 'gemini.api_key';

class AiAssistantService {
  final http.Client _http;
  final Uri _baseUri;
  final HostSecretStore _secretStore;
  String? _cachedGeminiApiKey;
  bool _geminiApiKeyLoaded = false;

  AiAssistantService({
    http.Client? httpClient,
    Uri? baseUri,
    HostSecretStore? secretStore,
  }) : _http = httpClient ?? http.Client(),
       _baseUri = baseUri ?? Uri.base,
       _secretStore = secretStore ?? PlatformHostSecretStore();

  Uri _endpoint(String path) => _baseUri.resolve(path);

  /// Whether the user has saved their own Gemini API key in this app.
  /// Synchronous view of the value loaded via [loadGeminiApiKey] or a save.
  bool get hasCachedGeminiApiKey =>
      _geminiApiKeyLoaded && (_cachedGeminiApiKey?.trim().isNotEmpty ?? false);

  Future<void> loadGeminiApiKey() async {
    if (_geminiApiKeyLoaded) return;
    String? value;
    try {
      value = (await _secretStore.readSecret(_geminiApiKeySecretKey))?.trim();
    } catch (_) {
      value = null;
    }
    _cachedGeminiApiKey = (value == null || value.isEmpty) ? null : value;
    _geminiApiKeyLoaded = true;
  }

  Future<bool> hasGeminiApiKey() async {
    await loadGeminiApiKey();
    return hasCachedGeminiApiKey;
  }

  Future<void> saveGeminiApiKey(String key) async {
    final clean = key.trim();
    if (clean.isEmpty) {
      await clearGeminiApiKey();
      return;
    }
    await _secretStore.writeSecret(_geminiApiKeySecretKey, clean);
    _cachedGeminiApiKey = clean;
    _geminiApiKeyLoaded = true;
  }

  Future<void> clearGeminiApiKey() async {
    try {
      await _secretStore.deleteSecret(_geminiApiKeySecretKey);
    } catch (_) {}
    _cachedGeminiApiKey = null;
    _geminiApiKeyLoaded = true;
  }

  Future<Map<String, String>> _headers(String? userEmail) async {
    await loadGeminiApiKey();
    final geminiKey = _cachedGeminiApiKey?.trim() ?? '';
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (userEmail != null && userEmail.trim().isNotEmpty)
        'X-Studio-User': userEmail.trim(),
      if (geminiKey.isNotEmpty) 'X-Gemini-Api-Key': geminiKey,
    };
  }

  Future<Map<String, dynamic>> _postJson(
    String path,
    Map<String, dynamic> body, {
    String? userEmail,
    Duration timeout = const Duration(seconds: 45),
  }) async {
    final response = await _http
        .post(
          _endpoint(path),
          headers: await _headers(userEmail),
          body: jsonEncode(body),
        )
        .timeout(timeout);
    final rawBody = utf8.decode(response.bodyBytes);
    dynamic decoded;
    try {
      decoded = jsonDecode(rawBody);
    } catch (_) {
      final ct = (response.headers['content-type'] ?? '').toLowerCase();
      final looksHtml = ct.contains('text/html') ||
          rawBody.trimLeft().toLowerCase().startsWith('<!doctype') ||
          rawBody.trimLeft().toLowerCase().startsWith('<html');
      if (looksHtml) {
        throw ApiException(
          'AI server gateway is temporarily unavailable or restarting (HTTP ${response.statusCode}). Please check the local Web host configuration and try again.',
          statusCode: response.statusCode,
        );
      }
      throw ApiException(
        'Unexpected server response (HTTP ${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final errMsg = decoded is Map<String, dynamic>
          ? (decoded['error'] as String? ?? 'HTTP ${response.statusCode}')
          : 'HTTP ${response.statusCode}';
      throw ApiException(errMsg, statusCode: response.statusCode);
    }
    return decoded as Map<String, dynamic>;
  }

  Future<AiStatus> getStatus() async {
    final response = await _http
        .get(
          _endpoint('/api/ai/status'),
          headers: await _headers(null),
        )
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      return const AiStatus(
        available: false,
        model: 'gemini-4-hydrogen',
        cloudflareFallbackAvailable: false,
        githubFallbackAvailable: false,
      );
    }
    final json = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return AiStatus.fromJson(json);
  }

  Future<AiChatResponse> chat({
    required List<AiChatMessage> messages,
    required String locale,
    String? userEmail,
    Map<String, dynamic>? fieldContext,
    Map<String, dynamic>? workflowContext,
    Map<String, dynamic>? helpContext,
    Map<String, dynamic>? siteContext,
  }) async {
    final json = await _postJson(
      '/api/ai/chat',
      {
        'messages': messages.map((m) => m.toJson()).toList(),
        'locale': locale,
        if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
        if (fieldContext != null) 'fieldContext': fieldContext,
        if (workflowContext != null) 'workflowContext': workflowContext,
        if (helpContext != null) 'helpContext': helpContext,
        if (siteContext != null) 'siteContext': siteContext,
      },
      userEmail: userEmail,
    );
    return AiChatResponse.fromJson(json);
  }

  Future<AiGeneratedImageResult> generateImage({
    required String prompt,
    required String locale,
    String style = 'editorial illustration',
    String? userEmail,
  }) async {
    final json = await _postJson(
      '/api/ai/generate-image',
      {
        'prompt': prompt,
        'style': style,
        'locale': locale,
        if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
      },
      userEmail: userEmail,
    );
    final svg = json['svg'] as String? ?? '';
    final alt = json['alt'] as String? ?? prompt;
    final title = json['title'] as String? ?? prompt;
    final pngBytes = await rasterizeSvgToPng(svg, width: 800, height: 600);
    return AiGeneratedImageResult(
      svg: svg,
      alt: alt,
      title: title,
      pngBytes: pngBytes,
    );
  }

  Future<AiGeneratedThemeResult> generateTheme({
    required String prompt,
    required String locale,
    String? userEmail,
    List<AiChatMessage>? chatHistory,
  }) async {
    final json = await _postJson(
      '/api/ai/generate-theme',
      {
        'prompt': prompt,
        'locale': locale,
        if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
        if (chatHistory != null && chatHistory.isNotEmpty)
          'chatHistory': chatHistory.map((m) => m.toJson()).toList(),
      },
      userEmail: userEmail,
    );
    final themeJson = (json['theme'] as Map<String, dynamic>?) ?? const {};
    final rawFiles = (json['files'] as Map<String, dynamic>?) ?? const {};
    final files = <String, String>{};
    rawFiles.forEach((k, v) {
      if (v is String) files[k] = v;
    });
    return AiGeneratedThemeResult(
      theme: InstalledTheme.fromJson(themeJson),
      files: files,
    );
  }

  Future<InstalledTheme> buildAndRegisterThemeBundle({
    required InstalledTheme theme,
    required Map<String, String> files,
    required OfflineStore store,
  }) async {
    final byteEntries = <String, Uint8List>{};
    files.forEach((path, content) {
      byteEntries[path] = Uint8List.fromList(utf8.encode(content));
    });
    final zipBytes = PureDartZip.encode(byteEntries);
    final entryPaths = PureDartZip.listEntryPaths(zipBytes);
    if (!isValidHugoThemeStructure(entryPaths)) {
      throw const ApiException(
        'Generated theme does not follow Asan Studio Hugo directory structure.',
      );
    }

    registerLocalThemeBundle(theme.id, zipBytes);
    try {
      final validation = await buildWithLocalHugo(
        jsonEncode(ContentV2.empty().toJson()),
        const {},
        themeId: theme.id,
      );
      if (validation != null && !validation.containsKey('index.html')) {
        throw const ApiException('Generated theme did not render index.html.');
      }
    } catch (e) {
      unregisterLocalThemeBundle(theme.id);
      if (e is ApiException) rethrow;
      throw ApiException('Theme validation failed: $e');
    }

    await store.writeInstalledThemeBundle(theme.id, base64Encode(zipBytes));
    final existingCustom = await store.readCustomThemes();
    final updatedCustom = [
      theme.copyWith(status: 'installed', compatible: true),
      ...existingCustom.where((t) => t.id != theme.id),
    ];
    await store.writeCustomThemes(updatedCustom);
    return theme.copyWith(status: 'installed', compatible: true);
  }

  Future<AiGeneratedPageResult> generatePage({
    required String prompt,
    required String locale,
    required List<Map<String, String>> existingCollections,
    String? userEmail,
    List<AiChatMessage>? chatHistory,
  }) async {
    final json = await _postJson(
      '/api/ai/generate-page',
      {
        'prompt': prompt,
        'locale': locale,
        'existingCollections': existingCollections,
        if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
        if (chatHistory != null && chatHistory.isNotEmpty)
          'chatHistory': chatHistory.map((m) => m.toJson()).toList(),
      },
      userEmail: userEmail,
    );
    return AiGeneratedPageResult.fromJson(json);
  }

  Future<List<AiGeneratedCollectionDef>> generateCollections({
    required String mode, // 'create' | 'import'
    required String prompt,
    required String rawInput,
    required String locale,
    String? userEmail,
    List<AiChatMessage>? chatHistory,
  }) async {
    final json = await _postJson(
      '/api/ai/generate-collections',
      {
        'mode': mode,
        'prompt': prompt,
        'rawInput': rawInput,
        'locale': locale,
        if (userEmail != null && userEmail.isNotEmpty) 'userEmail': userEmail,
        if (chatHistory != null && chatHistory.isNotEmpty)
          'chatHistory': chatHistory.map((m) => m.toJson()).toList(),
      },
      userEmail: userEmail,
      timeout: const Duration(seconds: 60),
    );
    return (json['collections'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(AiGeneratedCollectionDef.fromJson)
        .toList();
  }

  String _contentTypeFor(String path) {
    final ext = path.split('.').last.toLowerCase();
    return switch (ext) {
      'css' => 'text/css; charset=utf-8',
      'html' => 'text/html; charset=utf-8',
      'js' || 'mjs' => 'text/javascript; charset=utf-8',
      'json' || 'webmanifest' => 'application/json; charset=utf-8',
      'svg' => 'image/svg+xml',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'ico' => 'image/x-icon',
      _ => 'application/octet-stream',
    };
  }

  List<Map<String, dynamic>> _encodePublishFiles(Map<String, Uint8List> files) {
    final encoded = <Map<String, dynamic>>[];
    for (final entry in files.entries) {
      final value = base64Encode(entry.value);
      final filename = entry.key.split('/').last;
      final sep = filename.lastIndexOf('.');
      final ext = sep > 0 ? filename.substring(sep + 1) : '';
      final hash = blake3Hex(utf8.encode('$value$ext')).substring(0, 32);
      encoded.add({
        'path': entry.key,
        'hash': hash,
        'contentBase64': value,
        'contentType': _contentTypeFor(entry.key),
      });
    }
    return encoded;
  }

  Future<CloudflarePublishResult> publishCloudflareFallback({
    required String googleEmail,
    required String siteName,
    required String environment,
    required Map<String, Uint8List> files,
  }) async {
    final json = await _postJson(
      '/api/fallback-publish/cloudflare',
      {
        'googleEmail': googleEmail,
        'siteName': siteName,
        'environment': environment,
        'files': _encodePublishFiles(files),
      },
      userEmail: googleEmail,
      timeout: const Duration(minutes: 3),
    );
    return CloudflarePublishResult(
      url: json['url'] as String? ?? '',
      verified: json['verified'] as bool? ?? true,
      message: json['message'] as String?,
      environment: environment,
      projectName: json['projectName'] as String?,
      providerId: 'cloudflare-pages',
      totalFiles: (json['totalFiles'] as num?)?.toInt() ?? files.length,
      uploadedFiles: (json['uploadedFiles'] as num?)?.toInt() ?? files.length,
    );
  }

  Future<CloudflarePublishResult> publishGitHubFallback({
    String googleEmail = '',
    String? githubUsername,
    required String siteName,
    String? repoName,
    required String branch,
    required Map<String, Uint8List> files,
  }) async {
    final json = await _postJson(
      '/api/fallback-publish/github',
      {
        if (googleEmail.isNotEmpty) 'googleEmail': googleEmail,
        if (githubUsername != null && githubUsername.isNotEmpty)
          'githubUsername': githubUsername,
        if (repoName != null && repoName.isNotEmpty) 'repoName': repoName,
        'siteName': siteName,
        'branch': branch,
        'files': _encodePublishFiles(files),
      },
      userEmail: googleEmail.isEmpty ? null : googleEmail,
      timeout: const Duration(minutes: 3),
    );
    return CloudflarePublishResult(
      url: json['url'] as String? ?? '',
      verified: json['verified'] as bool? ?? true,
      message: json['message'] as String?,
      projectName: json['projectName'] as String?,
      providerId: 'github-pages',
      totalFiles: (json['totalFiles'] as num?)?.toInt() ?? files.length,
      uploadedFiles: (json['uploadedFiles'] as num?)?.toInt() ?? files.length,
    );
  }

  Future<CloudflarePublishResult> backupGitHubFallback({
    String googleEmail = '',
    String? githubUsername,
    required String siteName,
    String? repoName,
    String branch = 'main',
    required Map<String, Uint8List> files,
  }) async {
    final json = await _postJson(
      '/api/fallback-publish/github-backup',
      {
        if (googleEmail.isNotEmpty) 'googleEmail': googleEmail,
        if (githubUsername != null && githubUsername.isNotEmpty)
          'githubUsername': githubUsername,
        if (repoName != null && repoName.isNotEmpty) 'repoName': repoName,
        'siteName': siteName,
        'branch': branch,
        'files': _encodePublishFiles(files),
      },
      userEmail: googleEmail.isEmpty ? null : googleEmail,
      timeout: const Duration(minutes: 3),
    );
    return CloudflarePublishResult(
      url: json['url'] as String? ?? '',
      verified: json['verified'] as bool? ?? true,
      message: json['message'] as String?,
      projectName: json['projectName'] as String?,
      providerId: 'github-pages',
      totalFiles: (json['totalFiles'] as num?)?.toInt() ?? files.length,
      uploadedFiles: (json['uploadedFiles'] as num?)?.toInt() ?? files.length,
    );
  }
}
