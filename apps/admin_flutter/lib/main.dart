import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'core/i18n/studio_localizations.dart';
import 'core/theme/studio_theme.dart';
import 'screens/dashboard_shell.dart';
import 'services/api_client.dart';
import 'services/offline_media_service.dart';
import 'services/offline_store.dart';
import 'state/studio_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final store = OfflineStore();
  final mediaService = OfflineMediaService(store);
  final api = StudioApiClient(store: store);
  final controller = StudioController(
    store: store,
    mediaService: mediaService,
    api: api,
  );
  controller.init();
  runApp(StudioAdminApp(controller: controller));
}

class StudioAdminApp extends StatelessWidget {
  final StudioController controller;

  const StudioAdminApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final l10n = controller.l10n;
        return MaterialApp(
          title: l10n.t('app.adminTitle'),
          debugShowCheckedModeBanner: false,
          locale: controller.flutterLocale,
          supportedLocales: StudioLocaleRegistry.supportedFlutterLocales,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            FlutterQuillLocalizations.delegate,
          ],
          theme: StudioTheme.light(),
          darkTheme: StudioTheme.dark(),
          themeMode: controller.themeMode,
          builder: (context, child) {
            return StudioLocalizationScope(
              localizations: l10n,
              child: Directionality(
                textDirection: controller.textDirection,
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: DashboardShell(controller: controller),
        );
      },
    );
  }
}
