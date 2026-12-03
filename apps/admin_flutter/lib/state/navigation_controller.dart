import 'package:flutter/foundation.dart';
import '../core/routing/studio_route.dart';
import '../models/content_v2.dart';

/// Manages dashboard route stack and breadcrumb generation (SRP).
class NavigationController extends ChangeNotifier {
  List<StudioRoute> _stack = const [OverviewRoute()];

  StudioRoute get current => _stack.last;
  String get currentRoute => _stack.last.raw;
  bool get canGoBack => _stack.length > 1;

  bool goTo(String route) {
    if (route == currentRoute) return false;
    final parsed = StudioRouteParser.parse(route);
    if (parsed.isTopLevel) {
      _stack = [parsed];
    } else {
      _stack = [..._stack, parsed];
    }
    notifyListeners();
    return true;
  }

  bool goBack() {
    if (_stack.length <= 1) return false;
    _stack = _stack.sublist(0, _stack.length - 1);
    notifyListeners();
    return true;
  }

  List<BreadcrumbItem> breadcrumbs(ContentV2? content) {
    String? fallbackCollectionId;
    for (var i = _stack.length - 1; i >= 0; i--) {
      final r = _stack[i];
      if (r is CollectionItemsRoute) {
        fallbackCollectionId = r.collectionId;
        break;
      }
      if (r is CollectionSettingsRoute) {
        fallbackCollectionId = r.collectionId;
        break;
      }
    }
    return StudioRouteParser.breadcrumbsFor(
      current,
      content,
      fallbackCollectionId: fallbackCollectionId,
    );
  }
}
