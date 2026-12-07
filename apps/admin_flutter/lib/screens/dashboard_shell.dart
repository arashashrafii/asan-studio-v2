import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/i18n/studio_localizations.dart';
import '../core/routing/studio_route.dart';
import '../core/theme/studio_theme.dart';
import '../state/studio_controller.dart';
import '../widgets/account_signin_dialog.dart';
import '../widgets/asan_studio_logo.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/help_dialog.dart';
import '../widgets/language_selector_button.dart';
import '../widgets/studio_ui.dart';
import 'collection_create_screen.dart';
import 'collection_items_screen.dart';
import 'collection_settings_screen.dart';
import 'collections_screen.dart';
import 'item_editor_screen.dart';
import 'overview_screen.dart';
import 'page_editor_screen.dart';
import 'pages_screen.dart';
import 'preview_screen.dart';
import 'publish_screen.dart';
import 'settings_screen.dart';
import 'setup_screen.dart';

class DashboardShell extends StatefulWidget {
  final StudioController controller;

  const DashboardShell({super.key, required this.controller});

  static const _navItems = [
    ('overview', 'nav.overview', Icons.dashboard_outlined, Icons.dashboard_rounded),
    ('pages', 'nav.pages', Icons.article_outlined, Icons.article_rounded),
    (
      'collections',
      'nav.collections',
      Icons.folder_copy_outlined,
      Icons.folder_copy_rounded,
    ),
    ('settings', 'nav.settings', Icons.tune_rounded, Icons.tune_rounded),
    (
      'publish',
      'nav.publish',
      Icons.rocket_launch_outlined,
      Icons.rocket_launch_rounded,
    ),
  ];

  static const _mobileBarRoutes = ['overview', 'pages', 'collections', 'publish'];

  @override
  State<DashboardShell> createState() => _DashboardShellState();
}

class _DashboardShellState extends State<DashboardShell> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _collectionCreateKey = GlobalKey<CollectionCreateScreenState>();

  bool _isSelectedNav(String navRoute, StudioRoute current) {
    return switch (navRoute) {
      'overview' => current is OverviewRoute,
      'pages' => current is PagesRoute || current is PageEditorRoute,
      'collections' =>
        current is CollectionsRoute ||
          current is CollectionCreateRoute ||
          current is CollectionItemsRoute ||
          current is CollectionSettingsRoute ||
          current is ItemEditorRoute,
      'settings' => current is SettingsRoute,
      'publish' => current is PublishRoute,
      _ => false,
    };
  }

  int? _selectedRailIndex(StudioRoute current) {
    for (var i = 0; i < DashboardShell._navItems.length; i++) {
      if (_isSelectedNav(DashboardShell._navItems[i].$1, current)) {
        return i;
      }
    }
    return null;
  }

  void _handleSaveShortcut() {
    final c = widget.controller;
    if (c.dirty && !c.saving) {
      c.saveContent();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return AnimatedBuilder(
      animation: controller,
      builder: (ctx, _) {
        final l10n = ctx.l10n;
        if (controller.loading) {
          return Scaffold(
            body: StudioLoadingState(label: l10n.t('nav.studioLoading')),
          );
        }
        if (controller.needsSetup) {
          return SetupScreen(controller: controller);
        }

        return LayoutBuilder(
          builder: (ctx, constraints) {
            final width = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : MediaQuery.of(ctx).size.width;
            final isMobile = StudioBreakpoints.isMobile(width);
            final isTablet = StudioBreakpoints.isTablet(width);
            final isDesktop = StudioBreakpoints.isDesktop(width);

        final theme = Theme.of(ctx);
        final isDark = theme.brightness == Brightness.dark;
        final breadcrumbs = controller.breadcrumbs();
        final currentTitle = breadcrumbs.isNotEmpty
            ? breadcrumbs.last.label
            : l10n.t('app.title');
        final activeRoute = controller.parsedRoute;
        final hasPublishNotification =
            activeRoute is PublishRoute &&
            (controller.publishProgressMessage != null ||
                controller.publishError != null);
        final selectedRailIdx = _selectedRailIndex(activeRoute);

        final mobileSelectedIdx = DashboardShell._mobileBarRoutes.indexWhere(
          (r) => _isSelectedNav(r, activeRoute),
        );

        final workspaceScaffold = Scaffold(
          key: _scaffoldKey,
          drawer: isMobile
              ? Drawer(
                  child: SafeArea(
                    child: _SidebarContent(
                      controller: controller,
                      isSelected: (nav) => _isSelectedNav(nav, activeRoute),
                      showAccountControls: true,
                      onNavigate: (route) {
                        _scaffoldKey.currentState?.closeDrawer();
                        controller.goTo(route);
                      },
                    ),
                  ),
                )
              : null,
          appBar: AppBar(
            toolbarHeight: 64,
            automaticallyImplyLeading: false,
            leading: isMobile
                ? IconButton(
                    tooltip: l10n.t('app.menuTooltip'),
                    icon: const Icon(Icons.menu_rounded, size: 22),
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  )
                : null,
            titleSpacing: isMobile ? StudioSpacing.sm : StudioSpacing.xxl,
            title: Text(
              currentTitle,
              style: theme.textTheme.titleMedium,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              LanguageSelectorButton(controller: controller),
              const SizedBox(width: StudioSpacing.xs),
              if (!isMobile) ...[
                AccountBadgeButton(controller: controller),
                const SizedBox(width: StudioSpacing.xs),
              ],
              AiHelpAppBarButton(controller: controller),
              if (!isMobile)
                IconButton(
                  tooltip: isDark
                      ? l10n.t('app.lightModeTooltip')
                      : l10n.t('app.darkModeTooltip'),
                  icon: Icon(
                    isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  ),
                  onPressed: () => controller.toggleThemeMode(theme.brightness),
                ),
              const SizedBox(width: StudioSpacing.xs),
              IconButton(
                tooltip: activeRoute is PreviewRoute
                    ? l10n.t('nav.backToOverviewTooltip')
                    : l10n.t('nav.previewTooltip'),
                style: activeRoute is PreviewRoute
                    ? IconButton.styleFrom(
                        backgroundColor: theme.colorScheme.primaryContainer,
                        foregroundColor: theme.colorScheme.onPrimaryContainer,
                      )
                    : null,
                icon: Icon(
                  activeRoute is PreviewRoute
                      ? Icons.visibility_rounded
                      : Icons.visibility_outlined,
                ),
                onPressed: () {
                  controller.goTo(
                    activeRoute is PreviewRoute ? 'overview' : 'preview',
                  );
                },
              ),
              SizedBox(width: isMobile ? StudioSpacing.xs : StudioSpacing.md),
            ],
          ),
          bottomNavigationBar: isMobile
              ? NavigationBar(
                  selectedIndex: mobileSelectedIdx >= 0 ? mobileSelectedIdx : 0,
                  onDestinationSelected: (idx) {
                    controller.goTo(DashboardShell._mobileBarRoutes[idx]);
                  },
                  destinations: [
                    for (final r in DashboardShell._mobileBarRoutes)
                      ...DashboardShell._navItems
                          .where((item) => item.$1 == r)
                          .map(
                            (item) => NavigationDestination(
                              icon: Icon(item.$3, size: 20),
                              selectedIcon: Icon(item.$4, size: 20),
                              label: l10n.t(item.$2),
                            ),
                          ),
                  ],
                )
              : null,
          body: Column(
            children: [
              if (controller.message != null && !hasPublishNotification)
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    StudioSpacing.pagePadding(width),
                    StudioSpacing.md,
                    StudioSpacing.pagePadding(width),
                    0,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: StudioBreakpoints.contentMaxWidth,
                      ),
                      child: StudioAlertBanner(
                        tone: controller.messageIsError
                            ? StudioTone.danger
                            : StudioTone.info,
                        message: controller.message!,
                        onDismiss: controller.clearMessage,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(StudioSpacing.pagePadding(width)),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: StudioBreakpoints.contentMaxWidth,
                      ),
                      child: AnimatedSwitcher(
                        duration: StudioDurations.fast,
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeIn,
                        child: KeyedSubtree(
                          key: ValueKey(activeRoute.raw),
                          child: _buildCurrentScreen(activeRoute),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _BottomActionBar(
                controller: controller,
                collectionCreateKey: _collectionCreateKey,
              ),
            ],
          ),
        );

        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyS, control: true):
                _handleSaveShortcut,
            const SingleActivator(LogicalKeyboardKey.keyS, meta: true):
                _handleSaveShortcut,
          },
          child: FocusTraversalGroup(
            child: isMobile
                ? workspaceScaffold
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isDesktop)
                        Material(
                          color: theme.colorScheme.surfaceContainerLowest,
                          child: Container(
                            width: 256,
                            decoration: BoxDecoration(
                              border: BorderDirectional(
                                end: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                            child: SafeArea(
                              child: _SidebarContent(
                                controller: controller,
                                isSelected: (nav) =>
                                    _isSelectedNav(nav, activeRoute),
                                onNavigate: controller.goTo,
                              ),
                            ),
                          ),
                        )
                      else if (isTablet)
                        Material(
                          color: theme.colorScheme.surfaceContainerLowest,
                          child: Container(
                            width: 88,
                            decoration: BoxDecoration(
                              border: BorderDirectional(
                                end: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                            child: SafeArea(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    height: 64,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color:
                                              theme.colorScheme.outlineVariant,
                                        ),
                                      ),
                                    ),
                                    child: const AsanStudioLogo(
                                      height: 36,
                                      iconOnly: true,
                                    ),
                                  ),
                                  Expanded(
                                    child: NavigationRail(
                                      selectedIndex: selectedRailIdx,
                                      labelType: NavigationRailLabelType.all,
                                      onDestinationSelected: (idx) =>
                                          controller.goTo(
                                            DashboardShell._navItems[idx].$1,
                                          ),
                                      destinations: [
                                        for (final item
                                            in DashboardShell._navItems)
                                          NavigationRailDestination(
                                            icon: Icon(item.$3, size: 20),
                                            selectedIcon: Icon(
                                              item.$4,
                                              size: 20,
                                            ),
                                            label: Text(l10n.t(item.$2)),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      Expanded(child: workspaceScaffold),
                    ],
                  ),
          ),
        );
          },
        );
      },
    );
  }

  Widget _buildCurrentScreen(StudioRoute route) {
    final controller = widget.controller;
    return switch (route) {
      OverviewRoute() => OverviewScreen(controller: controller),
      PagesRoute() => PagesScreen(controller: controller),
      PageEditorRoute(:final pageId) => PageEditorScreen(
          controller: controller,
          pageId: pageId,
        ),
      CollectionsRoute() => CollectionsScreen(controller: controller),
      CollectionCreateRoute() => CollectionCreateScreen(
          key: _collectionCreateKey,
          controller: controller,
          showInlineActions: false,
        ),
      CollectionItemsRoute(:final collectionId) => CollectionItemsScreen(
          controller: controller,
          collectionId: collectionId,
        ),
      CollectionSettingsRoute(:final collectionId) => CollectionSettingsScreen(
          controller: controller,
          collectionId: collectionId,
        ),
      ItemEditorRoute(:final itemId) => ItemEditorScreen(
          controller: controller,
          itemId: itemId,
        ),
      PreviewRoute() => PreviewScreen(controller: controller),
      SettingsRoute() => SettingsScreen(controller: controller),
      PublishRoute() => PublishScreen(controller: controller),
    };
  }
}

class _SidebarContent extends StatelessWidget {
  final StudioController controller;
  final bool Function(String navRoute) isSelected;
  final ValueChanged<String> onNavigate;
  final bool showAccountControls;

  const _SidebarContent({
    required this.controller,
    required this.isSelected,
    required this.onNavigate,
    this.showAccountControls = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final siteName = controller.content?.site.name ?? l10n.t('app.title');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: StudioSpacing.lg),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const AsanStudioLogo(height: 32, iconOnly: true),
              const SizedBox(width: StudioSpacing.md),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.t('app.title'),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: StudioSpacing.xxs),
                    Text(
                      siteName,
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(
              horizontal: StudioSpacing.sm,
              vertical: StudioSpacing.sm,
            ),
            children: [
              for (final item in DashboardShell._navItems)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: StudioSpacing.xxs,
                  ),
                  child: Builder(
                    builder: (context) {
                      final active = isSelected(item.$1);
                      return ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        shape: RoundedRectangleBorder(
                          borderRadius: StudioRadius.medium,
                        ),
                        selected: active,
                        selectedTileColor: theme.colorScheme.primaryContainer,
                        selectedColor: theme.colorScheme.onPrimaryContainer,
                        leading: Icon(
                          active ? item.$4 : item.$3,
                          size: StudioIconSize.md,
                        ),
                        title: Text(
                          l10n.t(item.$2),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: active
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurface,
                          ),
                        ),
                        onTap: () => onNavigate(item.$1),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        if (showAccountControls)
          Container(
            padding: const EdgeInsets.all(StudioSpacing.md),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Expanded(child: AccountBadgeButton(controller: controller)),
                const SizedBox(width: StudioSpacing.xs),
                IconButton(
                  tooltip: isDark
                      ? l10n.t('app.lightModeTooltip')
                      : l10n.t('app.darkModeTooltip'),
                  icon: Icon(
                    isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                  ),
                  onPressed: () => controller.toggleThemeMode(theme.brightness),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  final StudioController controller;
  final GlobalKey<CollectionCreateScreenState> collectionCreateKey;

  const _BottomActionBar({
    required this.controller,
    required this.collectionCreateKey,
  });

  List<StudioBottomAction> _buildActions(BuildContext context) {
    final l10n = context.l10n;
    final route = controller.parsedRoute;
    final hasPending = controller.dirty || controller.pendingSync;
    final busy = controller.busy || controller.saving;

    final saveAction = StudioBottomAction(
      label: l10n.t('app.saveChanges'),
      tooltip: l10n.t('nav.saveTooltip'),
      icon: Icons.save_outlined,
      loading: controller.saving,
      variant: StudioActionVariant.primary,
      onPressed: (controller.saving || !hasPending)
          ? null
          : () => controller.saveContent(),
    );

    final discardAction = StudioBottomAction(
      label: l10n.t('app.discard'),
      tooltip: l10n.t('nav.discardTooltip'),
      icon: Icons.close_rounded,
      variant: StudioActionVariant.outlined,
      onPressed: controller.saving ? null : controller.discardChanges,
    );

    return switch (route) {
      PagesRoute() => [
          StudioBottomAction(
            label: l10n.t('app.add'),
            tooltip: l10n.t('nav.addPageTooltip'),
            icon: Icons.add_rounded,
            variant: hasPending
                ? StudioActionVariant.tonal
                : StudioActionVariant.primary,
            onPressed: () =>
                PagesScreen.showCreatePageDialog(context, controller),
          ),
          if (controller.dirty) discardAction,
          if (hasPending) saveAction,
        ],
      PageEditorRoute(:final pageId) => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backToPagesTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: () => controller.goTo('pages'),
          ),
          if (controller.findPage(pageId) != null) ...[
            StudioBottomAction(
              label: l10n.t('app.delete'),
              tooltip: l10n.t('nav.deletePageTooltip'),
              icon: Icons.delete_outline_rounded,
              variant: StudioActionVariant.danger,
              onPressed: () async {
                final page = controller.findPage(pageId);
                if (page == null) return;
                final confirmed = await showConfirmDialog(
                  context,
                  title: l10n.t('pages.deleteTitle'),
                  message: l10n.tf('pages.deleteConfirm', {
                    'title': page.title,
                  }),
                  confirmLabel: l10n.t('app.delete'),
                  destructive: true,
                );
                if (confirmed) {
                  controller.deletePage(page.id);
                }
              },
            ),
            StudioBottomAction(
              label: l10n.t('app.add'),
              tooltip: l10n.t('nav.addBlockTooltip'),
              icon: Icons.add_box_outlined,
              variant: StudioActionVariant.tonal,
              onPressed: () {
                final page = controller.findPage(pageId);
                if (page != null) {
                  PageEditorScreen.showAddBlockDialog(context, controller, page);
                }
              },
            ),
          ],
          if (controller.dirty) discardAction,
          saveAction,
        ],
      CollectionsRoute() => [
          StudioBottomAction(
            label: l10n.t('app.add'),
            tooltip: l10n.t('nav.addCollectionTooltip'),
            icon: Icons.add_rounded,
            variant: hasPending
                ? StudioActionVariant.tonal
                : StudioActionVariant.primary,
            onPressed: () => controller.goTo('collection:new'),
          ),
          if (controller.dirty) discardAction,
          if (hasPending) saveAction,
        ],
      CollectionCreateRoute() => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backToCollectionsTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: controller.goBack,
          ),
          StudioBottomAction(
            label: l10n.t('app.cancel'),
            tooltip: l10n.t('nav.cancelCollectionTooltip'),
            icon: Icons.close_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: controller.goBack,
          ),
          StudioBottomAction(
            label: l10n.t('app.saveChanges'),
            tooltip: l10n.t('nav.saveCollectionTooltip'),
            icon: Icons.save_outlined,
            variant: StudioActionVariant.primary,
            onPressed: () => collectionCreateKey.currentState?.submit(),
          ),
        ],
      CollectionItemsRoute(:final collectionId) => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backToCollectionsTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: () => controller.goTo('collections'),
          ),
          if (controller.findCollection(collectionId) != null) ...[
            StudioBottomAction(
              label: l10n.t('app.edit'),
              tooltip: l10n.t('nav.editCollectionTooltip'),
              icon: Icons.edit_outlined,
              variant: StudioActionVariant.outlined,
              onPressed: () =>
                  controller.goTo('collection-settings:$collectionId'),
            ),
            StudioBottomAction(
              label: l10n.t('app.add'),
              tooltip: l10n.t('nav.addItemTooltip'),
              icon: Icons.add_rounded,
              variant: hasPending
                  ? StudioActionVariant.tonal
                  : StudioActionVariant.primary,
              onPressed: () {
                final created = controller.createItem(collectionId);
                controller.goTo('item:${created.id}');
              },
            ),
          ],
          if (controller.dirty) discardAction,
          if (hasPending) saveAction,
        ],
      CollectionSettingsRoute(:final collectionId) => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backToItemsTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: () => controller.goTo('collection:$collectionId'),
          ),
          if (controller.findCollection(collectionId) != null)
            StudioBottomAction(
              label: l10n.t('app.delete'),
              tooltip: l10n.t('nav.deleteCollectionTooltip'),
              icon: Icons.delete_outline_rounded,
              variant: StudioActionVariant.danger,
              onPressed: () async {
                final col = controller.findCollection(collectionId);
                if (col == null) return;
                final confirmed = await showConfirmDialog(
                  context,
                  title: l10n.t('collections.deleteTitle'),
                  message: l10n.tf('collections.deleteConfirm', {
                    'name': col.name,
                  }),
                  confirmLabel: l10n.t('app.delete'),
                  destructive: true,
                );
                if (!confirmed) return;
                final err = controller.deleteCollection(col.id);
                if (err != null) {
                  controller.showMessage(err, isError: true);
                }
              },
            ),
          if (controller.dirty) discardAction,
          saveAction,
        ],
      ItemEditorRoute(:final itemId) => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backToItemsTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: () {
              final item = controller.findItem(itemId);
              if (item != null) {
                controller.goTo('collection:${item.collectionId}');
              } else {
                controller.goBack();
              }
            },
          ),
          if (controller.findItem(itemId) != null)
            StudioBottomAction(
              label: l10n.t('app.delete'),
              tooltip: l10n.t('nav.deleteItemTooltip'),
              icon: Icons.delete_outline_rounded,
              variant: StudioActionVariant.danger,
              onPressed: () async {
                final item = controller.findItem(itemId);
                if (item == null) return;
                final confirmed = await showConfirmDialog(
                  context,
                  title: l10n.t('itemEditor.deleteItem'),
                  message: l10n.tf('itemEditor.deleteConfirm', {
                    'name': item.title ?? item.slug,
                  }),
                  confirmLabel: l10n.t('app.delete'),
                  destructive: true,
                );
                if (confirmed) {
                  controller.deleteItem(item.id);
                }
              },
            ),
          if (controller.dirty) discardAction,
          saveAction,
        ],
      SettingsRoute() => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: controller.goBack,
          ),
          if (controller.dirty) discardAction,
          saveAction,
        ],
      PreviewRoute() => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: controller.goBack,
          ),
          StudioBottomAction(
            label: l10n.t('nav.rebuildLabel'),
            tooltip: l10n.t('nav.rebuildTooltip'),
            icon: Icons.refresh_rounded,
            variant: StudioActionVariant.tonal,
            onPressed: busy ? null : controller.buildLocalSite,
          ),
          if (hasPending) saveAction,
        ],
      PublishRoute() => [
          StudioBottomAction(
            label: l10n.t('app.back'),
            tooltip: l10n.t('nav.backTooltip'),
            icon: Icons.arrow_back_rounded,
            variant: StudioActionVariant.outlined,
            onPressed: controller.goBack,
          ),
          if (hasPending) saveAction,
        ],
      OverviewRoute() => [
          if (controller.dirty) discardAction,
          if (hasPending) saveAction,
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final actions = _buildActions(context);
    if (actions.isEmpty) {
      return const SizedBox.shrink();
    }
    return StudioBottomBarContainer(actions: actions);
  }
}
