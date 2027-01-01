import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/core/theme/studio_theme.dart';
import 'package:asan_studio/widgets/studio_ui.dart';

void main() {
  testWidgets('alert message is a single accessible live region', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    addTearDown(semantics.dispose);
    Future<void> show(String message, StudioTone tone) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Scaffold(
            body: Column(
              children: [
                StudioAlertBanner(tone: tone, message: message, announce: true),
                // The Settings tile can mirror this status visually, but
                // only the canonical controller banner announces it.
                StudioAlertBanner(tone: tone, message: message),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
    }

    Future<void> check(String message) async {
      expect(find.text(message), findsNWidgets(2));
      final finder = find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.liveRegion == true &&
            widget.properties.label == message,
      );
      expect(finder, findsOneWidget);
      final data = tester.getSemantics(finder).getSemanticsData();
      expect(data.label, message);
      expect(data.hasFlag(SemanticsFlag.isLiveRegion), isTrue);
    }

    const failed = 'The repository sample references a corrupt local image.';
    const success = 'Theme example data has been loaded successfully.';
    await show(failed, StudioTone.danger);
    await check(failed);
    await show(success, StudioTone.success);
    await check(success);
    expect(find.bySemanticsLabel(failed), findsNothing);
  });
}
