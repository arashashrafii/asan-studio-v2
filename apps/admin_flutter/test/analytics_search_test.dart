import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/services/analytics_search.dart';

void main() {
  group('Analytics and Search', () {
    final col = makePresetCollection(
      kind: 'content',
      name: 'پروژه‌ها',
      slug: 'projects',
      routeBase: 'projects',
      layout: 'grid',
      loading: 'show-more',
    );
    final richField =
        col.fields.firstWhere((f) => f.type == 'text' && f.format == 'rich');

    final data = ContentV2(
      site: const SiteConfig(name: 'استودیو'),
      pages: [
        const PageV2(
          id: 'p1',
          slug: 'about',
          title: 'درباره استودیو',
          published: true,
          description: DescriptionV2(source: 'manual', value: 'طراحی معماری و فضا'),
          blocks: [
            ImagePageBlock(
              media: MediaRef(
                src: '/media/11111111-1111-1111-1111-111111111111.webp',
                alt: 'نمای اصلی',
              ),
            ),
          ],
        ),
      ],
      collections: [col],
      items: [
        CollectionItemV2(
          id: 'i1',
          collectionId: col.id,
          slug: 'house-one',
          published: false,
          title: 'خانه آجری',
          coverImage: const MediaRef(
            src: '/media/11111111-1111-1111-1111-111111111111.webp',
            alt: 'کاور',
          ),
          description: const DescriptionV2(source: 'auto'),
          values: {
            richField.id: const RichTextDocumentV2(
              blocks: [
                RichFormattedBlock(
                  children: [
                    RichTextNode(text: 'پروژه مسکونی با مصالح بومی'),
                  ],
                ),
              ],
            ).toJson(),
          },
        ),
      ],
    );

    test('computeAnalyticsV2 aggregates counts, words, and deduplicated media', () {
      final analytics = computeAnalyticsV2(data);
      expect(analytics.pageCount, 1);
      expect(analytics.projectCount, 1);
      expect(analytics.publishedCount, 1);
      expect(analytics.draftCount, 1);
      expect(analytics.referencedMediaCount, 1);
      expect(analytics.totalWordCount, greaterThan(5));
    });

    test('searchContentV2 ranks title matches ahead of content matches', () {
      final results = searchContentV2(data, 'آجری');
      expect(results.length, 1);
      expect(results.first.target, 'item:i1');
      expect(results.first.matchedIn, 'title');

      final contentResults = searchContentV2(data, 'مصالح');
      expect(contentResults.length, 1);
      expect(contentResults.first.matchedIn, 'content');
    });
  });
}
