import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/content_v2.dart';
import 'api_client.dart';
import 'github_pages_publisher.dart';
import 'github_token_destination_guard.dart';
import 'host_secret_store.dart';
import 'theme_sample_cache_stub.dart'
    if (dart.library.js_interop) 'theme_sample_cache_web.dart' as sample_cache;

class ThemeSampleService {
  ThemeSampleService._();
  static int _requestNonce = 0;

  static Uri _freshUri(Uri uri) => uri.replace(queryParameters: {
        ...uri.queryParameters,
        '_asan_sample_refresh': '${DateTime.now().microsecondsSinceEpoch}-${_requestNonce++}',
      });

  static Future<void> _evictSample(Uri uri) async {
    try {
      await sample_cache.evictCachedSample(uri.toString());
    } catch (_) {
      // The unique URL still bypasses browser HTTP caching.
    }
  }

  static Map<String, String> _freshHeaders(Uri uri, String? accessToken) => {
        'Cache-Control': 'no-cache, no-store, max-age=0',
        'Pragma': 'no-cache',
        if (accessToken != null &&
            accessToken.isNotEmpty &&
            isAllowedGitHubTokenDestination(uri))
          'Authorization': 'Bearer $accessToken',
      };

  static ApiException _accessError(int statusCode) {
    if (statusCode >= 500) {
      return ApiException(
        'GitHub could not access the selected repository (HTTP $statusCode) '
        'because GitHub returned a server error. Try again later.',
        statusCode: statusCode,
      );
    }
    return ApiException(
      'GitHub could not access the selected repository (HTTP $statusCode). '
      'Sign in to GitHub with access to this repository, or check the '
      'repository name and branch, then try again.',
      statusCode: statusCode,
    );
  }

  static ApiException _invalidSampleError(String repo, String candidate) =>
      ApiException(
        'GitHub returned an invalid sample file ($candidate) in repository '
        '"$repo". Fix or replace that file in the repository, then try again.',
      );

  static Future<String?> readGitHubAccessToken() =>
      PlatformHostSecretStore().readSecret('github.pages.token');

  static ContentV2? loadAllLanguageSamplesFromThemeFiles(
    Map<String, Uint8List> files, {
    required String targetLang,
    String? explicitSamplePath,
  }) {
    final samples = <ContentV2>[];
    for (final language in ['en', 'fa']) {
      final sample = loadSampleFromThemeFiles(
        files,
        targetLang: language,
        explicitSamplePath: language == targetLang ? explicitSamplePath : null,
      );
      if (sample != null) samples.add(sample);
    }
    if (samples.isEmpty) return null;
    return _mergeLanguageSamples(samples, targetLang);
  }

  /// Returns null when GitHub cannot be reached so setup can work offline.
  /// If GitHub responds, both repository samples must be valid before import.
  static Future<ContentV2?> fetchAsanStarterSamples({
    required String repository,
    required String targetLang,
    String branch = 'main',
    http.Client? client,
    String? accessToken,
  }) async {
    final httpClient = GitHubTokenDestinationGuard(client ?? http.Client());
    final repo = GitHubPagesPublisher.normalizeRepoReference(repository);
    Future<ContentV2?> fetch(String filename, String language) async {
      final uri = Uri.https('raw.githubusercontent.com', '$repo/$branch/assets/$filename');
      await _evictSample(uri);
      final http.Response response;
      try {
        response = await httpClient
            .get(_freshUri(uri), headers: _freshHeaders(uri, accessToken))
            .timeout(const Duration(seconds: 8));
      } on TimeoutException {
        return null;
      } on http.ClientException {
        return null;
      }
      if (response.statusCode == 401 || response.statusCode == 403 || response.statusCode >= 500) {
        throw _accessError(response.statusCode);
      }
      if (response.statusCode != 200) {
        throw ApiException('GitHub could not find $filename in the selected repository (HTTP ${response.statusCode}). Check the repository name and branch, then try again.', statusCode: response.statusCode);
      }
      final ContentV2 sample;
      try {
        sample = parseSample(utf8.decode(response.bodyBytes), targetLang: language);
      } catch (_) {
        throw ApiException('GitHub returned an invalid sample file: $filename. Fix or replace that file in the repository, then try again.');
      }
      if (sample.pages.isEmpty && sample.collections.isEmpty) {
        throw ApiException('GitHub returned an empty sample file: $filename. Fix or replace that file in the repository, then try again.');
      }
      return sample;
    }

    try {
      final samples = await Future.wait([
        fetch('studio.json', 'en'),
        fetch('studio.fa.json', 'fa'),
      ]);
      if (samples.any((sample) => sample == null)) return null;
      return _mergeLanguageSamples(samples.whereType<ContentV2>(), targetLang);
    } finally {
      if (client == null) httpClient.close();
    }
  }

  static ContentV2 _mergeLanguageSamples(
    Iterable<ContentV2> samples,
    String targetLang,
  ) {
    final primary = samples.firstWhere(
      (sample) => sample.site.language == targetLang,
      orElse: () => samples.first,
    );
    final pages = [...primary.pages];
    final collections = [...primary.collections];
    final items = [...primary.items];
    for (final sample in samples.where((sample) => !identical(sample, primary))) {
      final collectionIds = <String, String>{};
      for (final collection in sample.collections) {
        final id = '${collection.id}-${sample.site.language}';
        final slug = '${collection.slug}-${sample.site.language}';
        collectionIds[collection.id] = id;
        collections.add(collection.copyWith(
          id: id,
          slug: slug,
          routeBase: slug,
        ));
      }
      for (final page in sample.pages) {
        pages.add(page.copyWith(
          id: '${page.id}-${sample.site.language}',
          slug: '${page.slug}-${sample.site.language}',
        ));
      }
      for (final item in sample.items) {
        items.add(item.copyWith(
          id: '${item.id}-${sample.site.language}',
          collectionId: collectionIds[item.collectionId] ?? item.collectionId,
          slug: '${item.slug}-${sample.site.language}',
        ));
      }
    }
    return ContentV2(
      site: primary.site,
      pages: pages,
      collections: collections,
      items: items,
    );
  }

  /// Converts either a native `ContentV2` JSON map or a Contract v1 `studio.json` projection into `ContentV2`.
  static ContentV2 parseSample(dynamic raw, {String? targetLang}) {
    final Map<String, dynamic> json;
    if (raw is String) {
      json = jsonDecode(raw) as Map<String, dynamic>;
    } else if (raw is Map<String, dynamic>) {
      json = raw;
    } else {
      throw const FormatException('Invalid sample data format.');
    }

    // If it's already a native ContentV2 export (contains 'pages' or 'collections')
    final hasNativePages = json['pages'] is List && (json['pages'] as List).isNotEmpty;
    final hasNativeCols = json['collections'] is List && (json['collections'] as List).isNotEmpty;
    if (hasNativePages || hasNativeCols) {
      return ContentV2.fromJson(json);
    }

    // If it's a Contract v1 studio.json or studio.fa.json with 'routes'
    if (json.containsKey('routes') && json['routes'] is Map) {
      return _parseContractV1Routes(json, targetLang: targetLang);
    }

    // Fallback if structure is unknown: try standard fromJson
    return ContentV2.fromJson(json);
  }

  static ContentV2 _parseContractV1Routes(
    Map<String, dynamic> json, {
    String? targetLang,
  }) {
    final routes = (json['routes'] as Map<String, dynamic>?) ?? {};
    final siteMap = (json['site'] as Map<String, dynamic>?) ?? {};
    final isFa = targetLang == 'fa' || (siteMap['language'] == 'fa') || (siteMap['direction'] == 'rtl');

    final site = SiteConfig(
      name: (siteMap['name'] as String? ?? 'AsanStarter').trim(),
      tagline: (siteMap['tagline'] as String? ?? '').trim(),
      email: (siteMap['email'] as String? ?? '').trim(),
      phone: (siteMap['phone'] as String? ?? '').trim(),
      language: targetLang ?? (siteMap['language'] as String? ?? (isFa ? 'fa' : 'en')),
      direction: isFa ? 'rtl' : (siteMap['direction'] as String? ?? 'ltr'),
    );

    final pages = <PageV2>[];
    final collections = <CollectionV2>[];
    final items = <CollectionItemV2>[];

    // 1. First pass: Identify collections from routes with 'listing'
    for (final entry in routes.entries) {
      final routePath = entry.key;
      final val = entry.value as Map<String, dynamic>? ?? {};
      if (val.containsKey('listing') && val['listing'] is Map) {
        final cleanSlug = _cleanSlug(routePath);
        final colSlug = cleanSlug.isEmpty ? 'projects' : cleanSlug;
        final colId = 'col-$colSlug';
        final listing = val['listing'] as Map<String, dynamic>;

        final rawCats = (listing['categoryFilter']?['categories'] as List<dynamic>? ?? const []);
        final categories = <CollectionCategory>[];
        for (final c in rawCats) {
          if (c is Map<String, dynamic>) {
            final catId = (c['id'] as String? ?? '').trim();
            final catName = (c['name'] as String? ?? catId).trim();
            if (catId.isNotEmpty) {
              categories.add(CollectionCategory(
                id: catId,
                slug: catId,
                name: catName,
              ));
            }
          }
        }

        final fields = <CollectionFieldV2>[];
        if (categories.isNotEmpty) {
          fields.add(CollectionFieldV2(
            id: 'fld-categories',
            type: 'category',
            label: isFa ? 'دسته‌بندی' : 'Categories',
            categories: categories,
          ));
        }
        fields.add(CollectionFieldV2(
          id: 'fld-date',
          type: 'text',
          label: isFa ? 'تاریخ' : 'Date',
          format: 'plain',
        ));
        fields.add(CollectionFieldV2(
          id: 'fld-body',
          type: 'text',
          label: isFa ? 'توضیحات' : 'Description',
          format: 'plain',
        ));

        collections.add(CollectionV2(
          id: colId,
          slug: colSlug,
          name: (val['heading'] as String? ?? val['title'] as String? ?? (isFa ? 'نمونه‌ها' : 'Projects')).trim(),
          kind: listing['kind'] as String? ?? 'content',
          listLayout: listing['listLayout'] as String? ?? 'grid',
          loading: listing['loading'] as String? ?? 'show-more',
          pageSize: (listing['pageSize'] as num?)?.toInt() ?? 6,
          routeBase: colSlug,
          fields: fields,
        ));
      }
    }

    // 2. Second pass: Identify collection items (routes under collections)
    for (final entry in routes.entries) {
      final routePath = entry.key;
      final val = entry.value as Map<String, dynamic>? ?? {};

      final trimmed = routePath.replaceAll(RegExp(r'^/+|/+$'), '');
      final parts = trimmed.split('/').where((s) => s != 'fa' && s.isNotEmpty).toList();

      if (parts.length >= 2) {
        final colSlug = parts[parts.length - 2];
        final itemSlug = parts.last;
        final matchedCol = collections.where((c) => c.slug == colSlug).firstOrNull;

        if (matchedCol != null) {
          final itemTitle = (val['heading'] as String? ?? val['title'] as String? ?? itemSlug).trim();
          final coverSrc = (val['coverImage']?['src'] as String?)?.trim();
          final coverAlt = (val['coverImage']?['alt'] as String?)?.trim();
          final manualDesc = (val['manualDescription'] as String? ?? val['description'] as String? ?? '').trim();

          final values = <String, dynamic>{};
          final rawFields = (val['fields'] as List<dynamic>? ?? const []).whereType<Map<String, dynamic>>();

          for (final f in rawFields) {
            final kind = f['kind'] as String?;
            if (kind == 'category') {
              final joined = f['joinedNames'] as String? ?? '';
              final assignedCatIds = <String>[];
              for (final cat in matchedCol.fields.where((f) => f.type == 'category').expand((f) => f.categories)) {
                if (joined.contains(cat.name) || joined.contains(cat.slug)) {
                  assignedCatIds.add(cat.id);
                }
              }
              if (assignedCatIds.isNotEmpty) {
                values['fld-categories'] = assignedCatIds;
              }
            } else if (kind == 'date') {
              values['fld-date'] = f['value'] as String? ?? '2026';
            } else if (kind == 'plain') {
              values['fld-body'] = f['value'] as String? ?? '';
            }
          }

          items.add(CollectionItemV2(
            id: 'item-$itemSlug',
            collectionId: matchedCol.id,
            slug: itemSlug,
            published: true,
            title: itemTitle,
            coverImage: coverSrc != null && coverSrc.isNotEmpty
                ? MediaRef(src: coverSrc, alt: coverAlt ?? itemTitle)
                : null,
            description: DescriptionV2(source: 'manual', value: manualDesc),
            values: values,
          ));
        }
      }
    }

    // 3. Third pass: Identify standalone pages (home, about, contact, etc.)
    for (final entry in routes.entries) {
      final routePath = entry.key;
      final val = entry.value as Map<String, dynamic>? ?? {};

      // Skip collection listings and collection items
      if (val.containsKey('listing')) continue;
      final trimmed = routePath.replaceAll(RegExp(r'^/+|/+$'), '');
      final parts = trimmed.split('/').where((s) => s != 'fa' && s.isNotEmpty).toList();
      if (parts.length >= 2) continue; // Item detail route

      final slug = parts.isEmpty ? 'home' : parts.first;
      final isHome = slug == 'home';
      if (isHome && val['hasHomePage'] == false) {
        continue;
      }
      final pageId = 'page-$slug';
      final pageTitle = isHome
          ? (val['heroTitle'] as String? ?? val['title'] as String? ?? (isFa ? 'خانه' : 'Home')).trim()
          : (val['pageTitle'] as String? ?? val['title'] as String? ?? slug).trim();
      final pageDesc = (val['manualDescription'] as String? ?? val['description'] as String? ?? '').trim();

      final blocks = <PageBlockV2>[];

      // Parse blocks if defined
      if (val.containsKey('blocks') && val['blocks'] is List) {
        for (final rawBlock in (val['blocks'] as List).whereType<Map<String, dynamic>>()) {
          try {
            blocks.add(PageBlockV2.fromJson(rawBlock));
          } catch (_) {}
        }
      }

      // If home page has fallbackCollection, add a collectionView block
      if (isHome && val.containsKey('fallbackCollection') && val['fallbackCollection'] is Map) {
        final fc = val['fallbackCollection'] as Map<String, dynamic>;
        final targetColSlug = (fc['collectionSlug'] as String? ?? 'projects').trim();
        final matchedCol = collections.where((c) => c.slug == targetColSlug).firstOrNull;
        if (matchedCol != null) {
          blocks.add(CollectionViewPageBlock(
            placementId: 'blk-home-collection',
            collectionId: matchedCol.id,
            view: fc['listLayout'] as String? ?? 'grid',
            limit: 6,
          ));
        }
      }

      // Ensure home has at least one content block
      if (isHome && blocks.isEmpty) {
        blocks.add(RichTextPageBlock(
          placementId: 'blk-home-intro',
          document: RichTextDocumentV2(
            blocks: [
              RichFormattedBlock(
                type: 'heading',
                level: 2,
                children: [
                  RichTextNode(text: pageTitle),
                ],
              ),
              RichFormattedBlock(
                type: 'paragraph',
                children: [
                  RichTextNode(text: pageDesc.isNotEmpty ? pageDesc : site.tagline),
                ],
              ),
            ],
          ),
        ));
      }

      pages.add(PageV2(
        id: pageId,
        slug: slug,
        title: pageTitle,
        published: true,
        description: DescriptionV2(source: 'manual', value: pageDesc),
        blocks: blocks,
      ));
    }

    return ContentV2(
      site: site,
      pages: pages,
      collections: collections,
      items: items,
    );
  }

  static String _cleanSlug(String raw) {
    return raw
        .replaceAll(RegExp(r'^/+|/+$'), '')
        .split('/')
        .where((s) => s != 'fa' && s.isNotEmpty)
        .join('-');
  }

  /// Tries to find and parse sample content from a set of theme files (e.g. from installed bundle or local files).
  static ContentV2? loadSampleFromThemeFiles(
    Map<String, Uint8List> files, {
    String? targetLang,
    String? explicitSamplePath,
  }) {
    if (files.isEmpty) return null;

    final candidates = <String>[];
    if (explicitSamplePath != null && explicitSamplePath.trim().isNotEmpty) {
      candidates.add(explicitSamplePath.trim());
    }

    if (targetLang == 'fa') {
      candidates.addAll([
        'assets/studio.fa.json',
        'studio.fa.json',
        'sample.fa.json',
        'sample-fa.json',
        'assets/sample.fa.json',
        'exampleSite/assets/studio.fa.json',
        'assets/studio.json',
        'studio.json',
        'sample.json',
        'content.json',
        'data/sample.json',
        'assets/sample/sara_rahanjam.json',
      ]);
    } else {
      candidates.addAll([
        'assets/studio.json',
        'studio.json',
        'sample.json',
        'content.json',
        'data/sample.json',
        'exampleSite/assets/studio.json',
        'assets/studio.fa.json',
        'studio.fa.json',
        'assets/sample/sara_rahanjam.json',
      ]);
    }

    for (final path in candidates) {
      if (files.containsKey(path)) {
        try {
          final raw = utf8.decode(files[path]!);
          final decoded = jsonDecode(raw);
          final parsed = parseSample(decoded, targetLang: targetLang);
          if (parsed.pages.isNotEmpty || parsed.collections.isNotEmpty) {
            return parsed;
          }
        } catch (_) {}
      }
    }

    return null;
  }

  /// Fetches sample content directly from a GitHub repository.
  static Future<ContentV2> fetchSampleFromGitHub({
    required String repoFullName,
    String? branch,
    String? targetLang,
    String? samplePath,
    http.Client? client,
    String? accessToken,
    GitHubPagesPublisher? publisher,
  }) async {
    final httpClient = GitHubTokenDestinationGuard(client ?? http.Client());
    final cleanRepo = GitHubPagesPublisher.normalizeRepoReference(repoFullName);
    final targetBranch = (branch != null && branch.trim().isNotEmpty) ? branch.trim() : 'main';

    final candidates = <String>[];
    if (samplePath != null && samplePath.trim().isNotEmpty) {
      candidates.add(samplePath.trim().replaceFirst(RegExp(r'^/+'), ''));
    }
    if (targetLang == 'fa') {
      candidates.addAll([
        'assets/studio.fa.json',
        'studio.fa.json',
        'sample.fa.json',
        'sample-fa.json',
        'assets/sample.fa.json',
        'exampleSite/assets/studio.fa.json',
        'assets/studio.json',
        'studio.json',
        'sample.json',
        'content.json',
        'data/sample.json',
      ]);
    } else {
      candidates.addAll([
        'assets/studio.json',
        'studio.json',
        'sample.json',
        'content.json',
        'data/sample.json',
        'exampleSite/assets/studio.json',
        'assets/studio.fa.json',
        'studio.fa.json',
      ]);
    }

    // 1. Direct raw HTTP requests to GitHub (fast, no rate-limit on public files)
    String? invalidCandidate;
    for (final candidate in candidates) {
      try {
        final rawUri = Uri.parse(
          'https://raw.githubusercontent.com/$cleanRepo/$targetBranch/$candidate',
        );
        await _evictSample(rawUri);
        final freshUri = _freshUri(rawUri);
        final res = await httpClient
            .get(freshUri, headers: _freshHeaders(rawUri, accessToken))
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 401 || res.statusCode == 403 || res.statusCode >= 500) {
          throw _accessError(res.statusCode);
        }
        if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
          try {
            final decoded = jsonDecode(utf8.decode(res.bodyBytes));
            final parsed = parseSample(decoded, targetLang: targetLang);
            if (parsed.pages.isNotEmpty || parsed.collections.isNotEmpty) {
              return parsed;
            }
            invalidCandidate ??= candidate;
          } catch (_) {
            invalidCandidate ??= candidate;
          }
        }
      } on ApiException {
        rethrow;
      } catch (_) {}
    }

    // 2. Fetch through GitHubPagesPublisher Git Tree Blobs API
    try {
      final githubPublisher = publisher ?? GitHubPagesPublisher(httpClient: httpClient);
      final files = await githubPublisher.fetchRepoThemeFiles(
        repoFullName: cleanRepo,
        branch: targetBranch,
        accessToken: accessToken,
      );
      final fromFiles = loadSampleFromThemeFiles(files, targetLang: targetLang);
      if (fromFiles != null) {
        return fromFiles;
      }
    } on ApiException {
      if (invalidCandidate != null) {
        throw _invalidSampleError(cleanRepo, invalidCandidate);
      }
      rethrow;
    } catch (_) {}

    if (invalidCandidate != null) {
      throw _invalidSampleError(cleanRepo, invalidCandidate);
    }
    throw ApiException(
      'No example data (studio.json or sample.json) found in GitHub repository "$cleanRepo". '
      'Check the repository name and branch (and your access for a private '
      'repository), then try again.',
    );
  }
}
