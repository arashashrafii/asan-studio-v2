import 'dart:io';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:asan_studio/services/api_client.dart';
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
