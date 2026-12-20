import 'dart:io';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/api_client.dart';
import 'package:asan_studio/services/github_token_destination_guard.dart';
import 'package:asan_studio/services/theme_sample_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ThemeSampleService', () {
    test(
      'fetches the selected theme repository samples for both languages',
      () async {
        final englishSample = File(
          '../../apps/site/themes/asan-starter/assets/studio.json',
        ).readAsStringSync();
        final persianSample = File(
          '../../apps/site/themes/asan-starter/assets/studio.fa.json',
        ).readAsStringSync();
        final requests = <Uri>[];
        expect(
          ThemeSampleService.parseSample(englishSample, targetLang: 'en').pages,
          isNotEmpty,
        );
        final client = MockClient((request) async {
          requests.add(request.url);
          if (request.url.path.endsWith('/assets/studio.json')) {
            return http.Response.bytes(utf8.encode(englishSample), 200);
          }
          if (request.url.path.endsWith('/assets/studio.fa.json')) {
            return http.Response.bytes(utf8.encode(persianSample), 200);
          }
          return http.Response('', 404);
        });

        final english = await ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'arashashrafii/asan-starter-theme',
          targetLang: 'en',
          client: client,
        );
        final persian = await ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'arashashrafii/asan-starter-theme',
          targetLang: 'fa',
          client: client,
        );

        expect(requests.first.path, contains('/main/assets/studio.json'));
        expect(
          requests.any(
            (uri) => uri.path.endsWith('/main/assets/studio.fa.json'),
          ),
          isTrue,
        );
        expect(
          english.pages.map((page) => page.title),
          contains('About This Starter Site'),
        );
        expect(
          english.items.map((item) => item.title),
          contains('Page Structure & Blocks'),
        );
        expect(persian.site.language, 'fa');
        expect(persian.site.direction, 'rtl');
        expect(
          persian.pages.map((page) => page.title),
          contains('دربارهٔ این سایت نمونه'),
        );
        expect(
          persian.items.map((item) => item.title),
          contains('معرفی ساختار صفحه'),
        );
      },
    );

    test('re-fetches changing sample data from the same public source', () async {
      const first = '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"First Public Version","published":true}],"collections":[]}';
      const second = '{"site":{"name":"Sample","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Latest Public Sample","published":true}],"collections":[]}';
      var fetchCount = 0;
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        fetchCount++;
        return http.Response.bytes(utf8.encode(fetchCount == 1 ? first : second), 200);
      });
      final initial = await ThemeSampleService.fetchSampleFromGitHub(
        repoFullName: 'public-owner/sample-repo', targetLang: 'en',
        samplePath: 'assets/studio.json', client: client,
      );
      final refreshed = await ThemeSampleService.fetchSampleFromGitHub(
        repoFullName: 'public-owner/sample-repo', targetLang: 'en',
        samplePath: 'assets/studio.json', client: client,
      );
      expect(fetchCount, 2);
      expect(requests[0].url.path, requests[1].url.path);
      expect(requests[0].url.toString(), isNot(requests[1].url.toString()));
      expect(requests[0].url.queryParameters.keys, contains('_asan_sample_refresh'));
      expect(initial.pages.map((p) => p.title), contains('First Public Version'));
      expect(refreshed.pages.map((p) => p.title), contains('Latest Public Sample'));
    });

    test('authenticated private repository failures are surfaced', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.host == 'raw.githubusercontent.com') return http.Response('', 404);
        return http.Response('{"message":"Not Found"}', 404);
      });
      await expectLater(
        ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'private-owner/sample-repo', targetLang: 'en',
          samplePath: 'assets/studio.json', client: client,
          accessToken: 'test-private-token',
        ),
        throwsA(isA<ApiException>()),
      );
      expect(requests, hasLength(greaterThan(1)));
      expect(requests.last.headers['authorization'], 'Bearer test-private-token');
    });

    test('authenticated private repository samples are fetched with the token', () async {
      const sample = '{"site":{"name":"Private","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Private Sample","published":true}],"collections":[]}';
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.host == 'raw.githubusercontent.com') return http.Response('', 404);
        if (request.url.path == '/repos/private-owner/sample-repo') {
          return http.Response('{"default_branch":"main"}', 200);
        }
        if (request.url.path == '/repos/private-owner/sample-repo/git/trees/main') {
          return http.Response('{"tree":[{"path":"assets/studio.json","type":"blob","sha":"sample-sha","size":${utf8.encode(sample).length}}]}', 200);
        }
        if (request.url.path == '/repos/private-owner/sample-repo/git/blobs/sample-sha') {
          return http.Response(jsonEncode({'encoding':'base64','content':base64Encode(utf8.encode(sample))}), 200);
        }
        return http.Response('', 404);
      });
      final content = await ThemeSampleService.fetchSampleFromGitHub(
        repoFullName: 'private-owner/sample-repo', targetLang: 'en',
        samplePath: 'assets/studio.json', client: client,
        accessToken: 'test-private-token',
      );
      expect(content.pages.map((page) => page.title), contains('Private Sample'));
      final apiRequests = requests.where((request) => request.url.host == 'api.github.com');
      expect(apiRequests, isNotEmpty);
      expect(apiRequests.every((request) => request.headers['authorization'] == 'Bearer test-private-token'), isTrue);
    });
    test('redirect to an untrusted host is refused and receives no token', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('', 302, headers: {'location': 'https://evil.example/steal.json'});
      });
      await expectLater(
        ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'owner/sample-repo', targetLang: 'en',
          samplePath: 'assets/studio.json', client: client,
          accessToken: 'secret-token',
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', contains('untrusted destination'),
        )),
      );
      expect(requests, hasLength(1));
      expect(requests.single.url.host, 'raw.githubusercontent.com');
      expect(requests.single.headers['authorization'], 'Bearer secret-token');
    });

    test('redirect to a GitHub content host is followed without the token', () async {
      const sample = '{"site":{"name":"S","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Redirected Sample","published":true}],"collections":[]}';
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.host == 'raw.githubusercontent.com') {
          return http.Response('', 302, headers: {'location': 'https://objects.githubusercontent.com/signed/sample.json'});
        }
        return http.Response(sample, 200);
      });
      final content = await ThemeSampleService.fetchSampleFromGitHub(
        repoFullName: 'owner/sample-repo', targetLang: 'en',
        samplePath: 'assets/studio.json', client: client,
        accessToken: 'secret-token',
      );
      expect(content.pages.map((page) => page.title), contains('Redirected Sample'));
      expect(requests, hasLength(2));
      expect(requests[0].headers['authorization'], 'Bearer secret-token');
      expect(requests[1].url.host, 'objects.githubusercontent.com');
      expect(requests[1].headers, isNot(contains('authorization')));
    });

    test('token guard strips Authorization for non-GitHub destinations', () async {
      final seen = <http.Request>[];
      final inner = MockClient((request) async {
        seen.add(request);
        return http.Response('ok', 200);
      });
      final guard = GitHubTokenDestinationGuard(inner);
      await guard.get(
        Uri.parse('https://evil.example/data.json'),
        headers: {'Authorization': 'Bearer secret-token'},
      );
      expect(seen.single.url.host, 'evil.example');
      expect(seen.single.headers, isNot(contains('authorization')));
      expect(
        isAllowedGitHubTokenDestination(
          Uri.parse('https://raw.githubusercontent.com/o/r/main/assets/studio.json'),
        ),
        isTrue,
      );
      expect(
        isAllowedGitHubTokenDestination(Uri.parse('https://api.github.com/repos/o/r')),
        isTrue,
      );
      expect(
        isAllowedGitHubTokenDestination(Uri.parse('https://objects.githubusercontent.com/x')),
        isFalse,
      );
    });

    test('starter access, missing and invalid responses explain the next step', () async {
      const enSample = '{"site":{"name":"S","language":"en"},"pages":[{"id":"p1","slug":"home","title":"Home","published":true}],"collections":[]}';
      await expectLater(
        ThemeSampleService.fetchAsanStarterSamples(
          repository: 'owner/starter', targetLang: 'en',
          client: MockClient((_) async => http.Response('', 401)),
          accessToken: 'secret-token',
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message',
          allOf(contains('401'), contains('Sign in')),
        )),
      );
      await expectLater(
        ThemeSampleService.fetchAsanStarterSamples(
          repository: 'owner/starter', targetLang: 'en',
          client: MockClient((request) async => request.url.path.endsWith('studio.fa.json')
              ? http.Response('', 404)
              : http.Response(enSample, 200)),
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message',
          allOf(contains('studio.fa.json'), contains('Check the repository')),
        )),
      );
      await expectLater(
        ThemeSampleService.fetchAsanStarterSamples(
          repository: 'owner/starter', targetLang: 'en',
          client: MockClient((_) async => http.Response('not json{{{', 200)),
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', contains('invalid sample file'),
        )),
      );
    });

    test('invalid JSON from a repository sample is reported as invalid, not missing', () async {
      final client = MockClient((request) async {
        if (request.url.host == 'raw.githubusercontent.com') {
          return http.Response('not json{{{', 200);
        }
        return http.Response('{"message":"Not Found"}', 404);
      });
      await expectLater(
        ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'owner/sample-repo', targetLang: 'en',
          samplePath: 'assets/studio.json', client: client,
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', contains('invalid sample file'),
        )),
      );
    });

    test('token guard requires HTTPS GitHub destinations on the default port', () async {
      final seen = <http.Request>[];
      final inner = MockClient((request) async {
        seen.add(request);
        return http.Response('ok', 200);
      });
      final guard = GitHubTokenDestinationGuard(inner);
      const auth = {'Authorization': 'Bearer secret-token'};

      await guard.get(Uri.parse('http://raw.githubusercontent.com/o/r/main/assets/studio.json'), headers: auth);
      await guard.get(Uri.parse('https://raw.githubusercontent.com:8443/o/r/main/assets/studio.json'), headers: auth);
      await guard.get(Uri.parse('https://api.github.com/repos/o/r'), headers: auth);

      expect(seen[0].headers, isNot(contains('authorization')), reason: 'plain HTTP must not receive the token');
      expect(seen[1].headers, isNot(contains('authorization')), reason: 'non-default port must not receive the token');
      expect(seen[2].headers['authorization'], 'Bearer secret-token');
      expect(
        isAllowedGitHubTokenDestination(Uri.parse('http://api.github.com/repos/o/r')),
        isFalse,
      );
      expect(
        isAllowedGitHubRedirectDestination(Uri.parse('http://objects.githubusercontent.com/signed')),
        isFalse,
      );
      expect(
        isAllowedGitHubRedirectDestination(Uri.parse('https://objects.githubusercontent.com/signed')),
        isTrue,
      );
    });

    test('redirect downgrade to HTTP is refused', () async {
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        return http.Response('', 302, headers: {'location': 'http://objects.githubusercontent.com/signed/sample.json'});
      });
      await expectLater(
        ThemeSampleService.fetchSampleFromGitHub(
          repoFullName: 'owner/sample-repo', targetLang: 'en',
          samplePath: 'assets/studio.json', client: client,
          accessToken: 'secret-token',
        ),
        throwsA(isA<ApiException>().having(
          (e) => e.message, 'message', contains('untrusted destination'),
        )),
      );
      expect(requests, hasLength(1));
    });

    test('guard converts redirect-after-POST to a bodiless GET without the token', () async {
      final seen = <http.Request>[];
      final inner = MockClient((request) async {
        seen.add(request);
        if (seen.length == 1) {
          return http.Response('', 302, headers: {'location': 'https://api.github.com/repos/o/r'});
        }
        return http.Response('done', 200);
      });
      final guard = GitHubTokenDestinationGuard(inner);
      final request = http.Request('POST', Uri.parse('https://api.github.com/repos/o/r/contents'))
        ..headers['Authorization'] = 'Bearer secret-token'
        ..headers['Content-Type'] = 'application/json'
        ..body = '{"x":1}';
      final response = await http.Response.fromStream(await guard.send(request));

      expect(response.statusCode, 200);
      expect(seen, hasLength(2));
      expect(seen[0].followRedirects, isFalse);
      expect(seen[0].method, 'POST');
      expect(seen[0].body, '{"x":1}');
      expect(seen[0].headers['authorization'], 'Bearer secret-token');
      expect(seen[1].method, 'GET');
      expect(seen[1].body, isEmpty);
      expect(seen[1].headers, isNot(contains('authorization')));
      expect(seen[1].headers, isNot(contains('content-type')));
    });

    test('parses Contract v1 studio.json into rich ContentV2', () {
      final sampleJson = File(
        '../../apps/site/themes/asan-starter/assets/studio.json',
      ).readAsStringSync();
      final content = ThemeSampleService.parseSample(
        sampleJson,
        targetLang: 'en',
      );

      expect(content.site.name, 'AsanStarter');
      expect(content.site.language, 'en');
      expect(content.site.direction, 'ltr');

      // Pages
      expect(content.pages.length, greaterThanOrEqualTo(2));
      final pageSlugs = content.pages.map((p) => p.slug).toList();
      expect(pageSlugs, containsAll(['about', 'contact']));

      // Collections
      expect(content.collections.length, 1);
      final col = content.collections.first;
      expect(col.slug, 'projects');
      expect(col.listLayout, 'grid');
      expect(col.fields.any((f) => f.type == 'category'), isTrue);

      // Items
      expect(content.items.length, 3);
      final itemSlugs = content.items.map((i) => i.slug).toList();
      expect(
        itemSlugs,
        containsAll(['page-structure', 'collection-layout', 'offline-assets']),
      );
      expect(content.items.every((i) => i.coverImage != null), isTrue);
    });

    test(
      'preserves demo home/hero, logo/favicon, nav titles, heading, eyebrow and link fields',
      () {
        final sampleJson = File(
          '../../apps/site/themes/asan-starter/assets/studio.json',
        ).readAsStringSync();
        final content = ThemeSampleService.parseSample(
          sampleJson,
          targetLang: 'en',
        );

        // Site branding survives the parser (was dropped end-to-end).
        expect(content.site.logo, '/images/logo.svg');
        expect(content.site.favicon, '/favicon.svg');

        // Demo home route (hasHomePage: false) is preserved as a real page:
        // hero title on the page, short nav title separate from it.
        final home = content.pages.firstWhere((p) => p.slug == 'home');
        expect(
          home.title,
          'Official Starter Theme for Fast, Offline-Ready Sites',
        );
        expect(home.navTitle, 'Home');
        expect(
          home.blocks.whereType<CollectionViewPageBlock>().single.heading,
          'Sample Projects',
        );

        // Page nav titles come from the contract nav, not long page titles.
        final about = content.pages.firstWhere((p) => p.slug == 'about');
        expect(about.title, 'About This Starter Site');
        expect(about.navTitle, 'About');

        // Collection name is the route title; heading/nav title preserved.
        final col = content.collections.single;
        expect(col.name, 'Projects');
        expect(col.heading, 'Sample Projects');
        expect(col.navTitle, isNull); // route/nav title already "Projects"
        expect(
          col.fields.any((f) => f.id == 'fld-link' && f.type == 'link'),
          isTrue,
        );

        // Items keep eyebrow + back-link field values.
        for (final item in content.items) {
          expect(item.eyebrow, 'Sample Projects');
          expect(item.values['fld-link'], {
            'href': '/projects/',
            'label': 'Back to Sample Projects',
          });
        }

        // Everything round-trips through ContentV2 JSON unchanged.
        final roundTrip = ContentV2.fromJson(content.toJson());
        expect(roundTrip.site.logo, '/images/logo.svg');
        expect(roundTrip.site.favicon, '/favicon.svg');
        final rtHome = roundTrip.pages.firstWhere((p) => p.slug == 'home');
        expect(rtHome.title, home.title);
        expect(rtHome.navTitle, 'Home');
        expect(
          rtHome.blocks.whereType<CollectionViewPageBlock>().single.heading,
          'Sample Projects',
        );
        final rtCol = roundTrip.collections.single;
        expect(rtCol.name, 'Projects');
        expect(rtCol.heading, 'Sample Projects');
        final rtItem = roundTrip.items.first;
        expect(rtItem.eyebrow, 'Sample Projects');
        expect(rtItem.values['fld-link'], {
          'href': '/projects/',
          'label': 'Back to Sample Projects',
        });
      },
    );

    test('renamed starter site keeps its home hero after parse', () {
      final sampleJson = File(
        '../../apps/site/themes/asan-starter/assets/studio.json',
      ).readAsStringSync();
      final parsed = ThemeSampleService.parseSample(
        sampleJson,
        targetLang: 'en',
      );
      // Setup lets the user rename the site; the hero must not depend on
      // the site name anymore.
      final renamed = parsed.copyWith(
        site: parsed.site.copyWith(name: 'My Own Studio'),
      );
      final home = renamed.pages.firstWhere((p) => p.slug == 'home');
      expect(
        home.title,
        'Official Starter Theme for Fast, Offline-Ready Sites',
      );
      expect(home.navTitle, 'Home');
    });

    test(
      'bilingual theme-file samples merge with preserved home and branding',
      () {
        final enBytes = File(
          '../../apps/site/themes/asan-starter/assets/studio.json',
        ).readAsBytesSync();
        final faBytes = File(
          '../../apps/site/themes/asan-starter/assets/studio.fa.json',
        ).readAsBytesSync();
        final merged = ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
          {
            'assets/studio.json': enBytes,
            'assets/studio.fa.json': faBytes,
          },
          targetLang: 'en',
        );
        expect(merged, isNotNull);
        expect(merged!.site.logo, '/images/logo.svg');
        expect(merged.site.favicon, '/favicon.svg');
        expect(merged.pages.map((p) => p.slug), contains('home'));
        final home = merged.pages.firstWhere((p) => p.slug == 'home');
        expect(home.navTitle, 'Home');
        expect(
          home.blocks.whereType<CollectionViewPageBlock>().single.heading,
          'Sample Projects',
        );
        // Issue #26 P2: Persian variants are paired translations, not
        // suffixed duplicates — same slugs, own language tag, shared
        // translation group with the English primary.
        expect(merged.pages.map((p) => p.slug), isNot(contains('home-fa')));
        final faHome =
            merged.pages.firstWhere((p) => p.slug == 'home' && p.language == 'fa');
        expect(faHome.translationGroupId, home.id);
        expect(faHome.id, isNot(home.id));
        expect(home.language, 'en');
        expect(merged.site.defaultLanguage, 'en');
        expect(merged.site.effectiveEnabledLanguages, ['en', 'fa']);
        // Collections pair by listing route; slugs carry no suffix.
        final enCol = merged.collections.singleWhere((c) => c.language == 'en');
        final faCol = merged.collections.singleWhere((c) => c.language == 'fa');
        expect(faCol.slug, enCol.slug);
        expect(faCol.routeBase, enCol.routeBase);
        expect(faCol.translationGroupId, enCol.id);
        // Field ids stay stable across variants (shared structure).
        expect(
          faCol.fields.map((f) => f.id),
          enCol.fields.map((f) => f.id),
        );
        // Items pair by slug within the paired collection.
        final enItem = merged.items.firstWhere((i) => i.language == 'en');
        final faItem = merged.items.firstWhere(
          (i) =>
              i.language == 'fa' &&
              i.collectionId == faCol.id &&
              i.slug == enItem.slug,
        );
        expect(faItem.slug, enItem.slug);
        expect(faItem.translationGroupId, enItem.id);
        // Shared media bytes are referenced per variant (localized
        // alt/title preserved, no duplicated media records).
        expect(faItem.coverImage!.src, enItem.coverImage!.src);
        expect(faItem.coverImage!.alt, isNot(enItem.coverImage!.alt));
        // Paired content validates cleanly.
        expect(validateContentV2(merged), isEmpty);
      },
    );

    test(
      'bilingual merge with fa target makes fa the default language',
      () {
        final enBytes = File(
          '../../apps/site/themes/asan-starter/assets/studio.json',
        ).readAsBytesSync();
        final faBytes = File(
          '../../apps/site/themes/asan-starter/assets/studio.fa.json',
        ).readAsBytesSync();
        final merged = ThemeSampleService.loadAllLanguageSamplesFromThemeFiles(
          {
            'assets/studio.json': enBytes,
            'assets/studio.fa.json': faBytes,
          },
          targetLang: 'fa',
        )!;
        expect(merged.site.defaultLanguage, 'fa');
        expect(merged.site.effectiveEnabledLanguages, containsAll(['fa', 'en']));
        final faHome =
            merged.pages.firstWhere((p) => p.slug == 'home' && p.language == 'fa');
        final enHome =
            merged.pages.firstWhere((p) => p.slug == 'home' && p.language == 'en');
        expect(enHome.translationGroupId, faHome.id);
        expect(validateContentV2(merged), isEmpty);
      },
    );

    test('parses Contract v1 studio.fa.json into Persian ContentV2', () {
      final sampleJson = File(
        '../../apps/site/themes/asan-starter/assets/studio.fa.json',
      ).readAsStringSync();
      final content = ThemeSampleService.parseSample(
        sampleJson,
        targetLang: 'fa',
      );

      expect(content.site.name, 'AsanStarter');
      expect(content.site.language, 'fa');
      expect(content.site.direction, 'rtl');

      // Pages
      expect(content.pages.length, greaterThanOrEqualTo(2));
      final pageSlugs = content.pages.map((p) => p.slug).toList();
      expect(pageSlugs, containsAll(['about', 'contact']));

      // Collections
      expect(content.collections.length, 1);
      final col = content.collections.first;
      expect(col.slug, 'projects');
      expect(col.fields.any((f) => f.type == 'category'), isTrue);

      // Items
      expect(content.items.length, 3);
      final itemSlugs = content.items.map((i) => i.slug).toList();
      expect(
        itemSlugs,
        containsAll(['page-structure', 'collection-layout', 'offline-assets']),
      );
    });
  });
}
