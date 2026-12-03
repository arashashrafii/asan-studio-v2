import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/core/routing/studio_route.dart';
import 'package:asan_studio/models/content_v2.dart';
import 'package:asan_studio/state/navigation_controller.dart';

void main() {
  test('StudioRouteParser parses top-level and nested routes safely', () {
    expect(StudioRouteParser.parse('overview'), isA<OverviewRoute>());
    expect(StudioRouteParser.parse('pages'), isA<PagesRoute>());
    expect(StudioRouteParser.parse('page:p1'), isA<PageEditorRoute>());
    expect(StudioRouteParser.parse('collection:new'), isA<CollectionCreateRoute>());
    expect(StudioRouteParser.parse('collection:c1'), isA<CollectionItemsRoute>());
    expect(
      StudioRouteParser.parse('collection-settings:c1'),
      isA<CollectionSettingsRoute>(),
    );
    expect(StudioRouteParser.parse('item:i1'), isA<ItemEditorRoute>());
    expect(StudioRouteParser.parse('settings'), isA<SettingsRoute>());
    expect(StudioRouteParser.parse('publish'), isA<PublishRoute>());
    expect(StudioRouteParser.parse('preview'), isA<PreviewRoute>());
  });

  test('NavigationController maintains stack and breadcrumbs accurately', () {
    final nav = NavigationController();
    expect(nav.currentRoute, 'overview');
    expect(nav.canGoBack, isFalse);

    nav.goTo('collections');
    expect(nav.canGoBack, isFalse);

    nav.goTo('collection:col-1');
    nav.goTo('item:item-1');
    expect(nav.canGoBack, isTrue);

    final crumbs = nav.breadcrumbs(ContentV2.empty());
    expect(crumbs.map((c) => c.route).toList(), [
      'overview',
      'collections',
      'collection:col-1',
      'item:item-1',
    ]);

    expect(nav.goBack(), isTrue);
    expect(nav.currentRoute, 'collection:col-1');

    nav.goTo('preview');
    expect(nav.current, isA<PreviewRoute>());
    expect(nav.canGoBack, isFalse);

    nav.goTo('settings');
    expect(nav.canGoBack, isFalse);
  });
}
