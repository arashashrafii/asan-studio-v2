import '../i18n/studio_localizations.dart';
import '../../models/content_v2.dart';

class BreadcrumbItem {
  final String label;
  final String route;

  const BreadcrumbItem({required this.label, required this.route});
}

/// Closed hierarchy of dashboard routes parsed from string route identifiers.
sealed class StudioRoute {
  final String raw;
  const StudioRoute(this.raw);

  bool get isTopLevel => false;
}

final class OverviewRoute extends StudioRoute {
  const OverviewRoute() : super('overview');
  @override
  bool get isTopLevel => true;
}

final class PagesRoute extends StudioRoute {
  const PagesRoute() : super('pages');
  @override
  bool get isTopLevel => true;
}

final class PageEditorRoute extends StudioRoute {
  final String pageId;
  const PageEditorRoute(this.pageId) : super('page:$pageId');
}

final class CollectionsRoute extends StudioRoute {
  const CollectionsRoute() : super('collections');
  @override
  bool get isTopLevel => true;
}

final class CollectionCreateRoute extends StudioRoute {
  const CollectionCreateRoute() : super('collection:new');
}

final class CollectionItemsRoute extends StudioRoute {
  final String collectionId;
  const CollectionItemsRoute(this.collectionId)
      : super('collection:$collectionId');
}

final class CollectionSettingsRoute extends StudioRoute {
  final String collectionId;
  const CollectionSettingsRoute(this.collectionId)
      : super('collection-settings:$collectionId');
}

final class ItemEditorRoute extends StudioRoute {
  final String itemId;
  const ItemEditorRoute(this.itemId) : super('item:$itemId');
}

final class SettingsRoute extends StudioRoute {
  const SettingsRoute() : super('settings');
  @override
  bool get isTopLevel => true;
}

final class PublishRoute extends StudioRoute {
  const PublishRoute() : super('publish');
  @override
  bool get isTopLevel => true;
}

final class PreviewRoute extends StudioRoute {
  const PreviewRoute() : super('preview');
  @override
  bool get isTopLevel => true;
}

class StudioRouteParser {
  const StudioRouteParser._();

  static StudioRoute parse(String raw) {
    if (raw == 'overview') return const OverviewRoute();
    if (raw == 'pages') return const PagesRoute();
    if (raw.startsWith('page:')) {
      return PageEditorRoute(raw.substring(5));
    }
    if (raw == 'collections') return const CollectionsRoute();
    if (raw == 'collection:new') return const CollectionCreateRoute();
    if (raw.startsWith('collection:')) {
      return CollectionItemsRoute(raw.substring(11));
    }
    if (raw.startsWith('collection-settings:')) {
      return CollectionSettingsRoute(raw.substring(20));
    }
    if (raw.startsWith('item:')) {
      return ItemEditorRoute(raw.substring(5));
    }
    if (raw == 'settings') return const SettingsRoute();
    if (raw == 'publish') return const PublishRoute();
    if (raw == 'preview') return const PreviewRoute();
    return const OverviewRoute();
  }

  static List<BreadcrumbItem> breadcrumbsFor(
    StudioRoute route,
    ContentV2? content, {
    String? fallbackCollectionId,
  }) {
    final l10n = StudioLocalizations.current;
    final items = <BreadcrumbItem>[
      BreadcrumbItem(label: l10n.t('nav.breadcrumbHome'), route: 'overview'),
    ];

    PageV2? findPage(String id) =>
        content?.pages.where((p) => p.id == id).firstOrNull;
    CollectionV2? findCollection(String id) =>
        content?.collections.where((c) => c.id == id).firstOrNull;
    CollectionItemV2? findItem(String id) =>
        content?.items.where((i) => i.id == id).firstOrNull;

    switch (route) {
      case OverviewRoute():
        break;
      case PagesRoute():
        items.add(BreadcrumbItem(label: l10n.t('nav.pages'), route: 'pages'));
      case PageEditorRoute(:final pageId, :final raw):
        final page = findPage(pageId);
        items.add(BreadcrumbItem(label: l10n.t('nav.pages'), route: 'pages'));
        items.add(
          BreadcrumbItem(
            label: page?.title ?? l10n.t('nav.breadcrumbEditPage'),
            route: raw,
          ),
        );
      case CollectionsRoute():
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.collections'),
            route: 'collections',
          ),
        );
      case CollectionCreateRoute(:final raw):
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.collections'),
            route: 'collections',
          ),
        );
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.breadcrumbNewCollection'),
            route: raw,
          ),
        );
      case CollectionItemsRoute(:final collectionId, :final raw):
        final c = findCollection(collectionId);
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.collections'),
            route: 'collections',
          ),
        );
        items.add(
          BreadcrumbItem(
            label: c?.name ?? l10n.t('nav.breadcrumbCollection'),
            route: raw,
          ),
        );
      case CollectionSettingsRoute(:final collectionId, :final raw):
        final c = findCollection(collectionId);
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.collections'),
            route: 'collections',
          ),
        );
        items.add(
          BreadcrumbItem(
            label: c?.name ?? l10n.t('nav.breadcrumbCollection'),
            route: 'collection:$collectionId',
          ),
        );
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.breadcrumbCollectionSettings'),
            route: raw,
          ),
        );
      case ItemEditorRoute(:final itemId, :final raw):
        final item = findItem(itemId);
        final colId = item?.collectionId ?? fallbackCollectionId;
        final c = colId != null ? findCollection(colId) : null;
        items.add(
          BreadcrumbItem(
            label: l10n.t('nav.collections'),
            route: 'collections',
          ),
        );
        if (c != null) {
          items.add(
            BreadcrumbItem(label: c.name, route: 'collection:${c.id}'),
          );
        } else if (colId != null) {
          items.add(
            BreadcrumbItem(
              label: l10n.t('nav.breadcrumbCollection'),
              route: 'collection:$colId',
            ),
          );
        }
        items.add(
          BreadcrumbItem(
            label: item?.title ?? item?.slug ?? l10n.t('nav.breadcrumbEditItem'),
            route: raw,
          ),
        );
      case SettingsRoute():
        items.add(
          BreadcrumbItem(label: l10n.t('nav.settings'), route: 'settings'),
        );
      case PublishRoute():
        items.add(
          BreadcrumbItem(label: l10n.t('nav.publish'), route: 'publish'),
        );
      case PreviewRoute():
        items.add(
          BreadcrumbItem(label: l10n.t('nav.preview'), route: 'preview'),
        );
    }

    return items;
  }
}
