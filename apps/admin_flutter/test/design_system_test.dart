import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/core/theme/studio_theme.dart';
import 'package:asan_studio/widgets/help_dialog.dart';
import 'package:asan_studio/widgets/studio_ui.dart';

void main() {
  group('StudioTheme and design tokens', () {
    test('light and dark themes expose M3 ColorScheme and StudioSemanticColors',
        () {
      final light = StudioTheme.light();
      final dark = StudioTheme.dark();

      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.appBarTheme.toolbarHeight, 64);

      final lightSemantic = light.extension<StudioSemanticColors>();
      final darkSemantic = dark.extension<StudioSemanticColors>();
      expect(lightSemantic, isNotNull);
      expect(darkSemantic, isNotNull);
      expect(lightSemantic!.successAccent, isNot(darkSemantic!.successAccent));

      final lerped = lightSemantic.lerp(darkSemantic, 0.5);
      expect(lerped, isA<StudioSemanticColors>());
    });

    test('StudioBreakpoints classify mobile, tablet, and desktop widths', () {
      expect(StudioBreakpoints.isMobile(390), isTrue);
      expect(StudioBreakpoints.isTablet(390), isFalse);
      expect(StudioBreakpoints.isDesktop(390), isFalse);

      expect(StudioBreakpoints.isMobile(768), isFalse);
      expect(StudioBreakpoints.isTablet(768), isTrue);
      expect(StudioBreakpoints.isDesktop(768), isFalse);

      expect(StudioBreakpoints.isDesktop(1024), isTrue);
      expect(StudioSpacing.pagePadding(390), StudioSpacing.md);
      expect(StudioSpacing.pagePadding(768), StudioSpacing.lg);
      expect(StudioSpacing.pagePadding(1280), StudioSpacing.xxl);
    });
  });

  group('HelpButton and responsive bottom toolbar components', () {
    testWidgets('HelpButton opens help popup and closes when tapping outside',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: const Scaffold(
            body: Center(
              child: HelpButton(
                title: 'راهنمای آزمایشی',
                description: 'توضیح کوتاه برای بررسی پاپ‌آپ راهنما.',
              ),
            ),
          ),
        ),
      );

      final helpFinder = find.byIcon(Icons.help_outline_rounded);
      expect(helpFinder, findsOneWidget);

      await tester.tap(helpFinder);
      await tester.pumpAndSettle();

      expect(find.text('راهنمای آزمایشی'), findsOneWidget);
      expect(
          find.text('توضیح کوتاه برای بررسی پاپ‌آپ راهنما.'), findsOneWidget);

      await tester.tapAt(const Offset(8, 8));
      await tester.pumpAndSettle();

      expect(find.text('راهنمای آزمایشی'), findsNothing);
    });

    testWidgets(
        'StudioAdaptiveActionButton renders uniform 42px framed buttons on desktop and mobile',
        (tester) async {
      var tapped = 0;
      final actions = [
        StudioBottomAction(
          label: 'بازگشت',
          tooltip: 'بازگشت',
          icon: Icons.arrow_back_rounded,
          onPressed: () {},
          variant: StudioActionVariant.outlined,
        ),
        StudioBottomAction(
          label: 'متنی',
          tooltip: 'متنی',
          icon: Icons.info_outline_rounded,
          onPressed: () {},
          variant: StudioActionVariant.text,
        ),
        StudioBottomAction(
          label: 'حذف',
          tooltip: 'حذف',
          icon: Icons.delete_outline_rounded,
          onPressed: () {},
          variant: StudioActionVariant.danger,
        ),
        StudioBottomAction(
          label: 'ذخیره',
          tooltip: 'ذخیره تغییرات',
          icon: Icons.save_outlined,
          onPressed: () => tapped++,
          variant: StudioActionVariant.primary,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Scaffold(
            body: Row(
              children: [
                for (final action in actions)
                  StudioAdaptiveActionButton(action: action, compact: false),
              ],
            ),
          ),
        ),
      );
      expect(find.bySubtype<OutlinedButton>(), findsNWidgets(3));
      expect(find.bySubtype<FilledButton>(), findsOneWidget);
      expect(find.bySubtype<TextButton>(), findsNothing);

      for (final label in ['بازگشت', 'متنی', 'حذف', 'ذخیره']) {
        final size = tester.getSize(find.ancestor(
          of: find.text(label),
          matching: find.byType(Tooltip),
        ));
        expect(size.height, 42);
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Scaffold(
            body: StudioAdaptiveActionButton(
              action: actions.last,
              compact: true,
            ),
          ),
        ),
      );
      expect(find.text('ذخیره'), findsNothing);
      expect(find.byIcon(Icons.save_outlined), findsOneWidget);
      expect(find.byTooltip('ذخیره تغییرات'), findsOneWidget);

      final box = tester.getSize(find.bySubtype<IconButton>());
      expect(box.width, greaterThanOrEqualTo(42));
      expect(box.height, greaterThanOrEqualTo(42));

      await tester.tap(find.bySubtype<IconButton>());
      expect(tapped, 1);
    });

    testWidgets(
        'StudioBottomBarContainer aligns actions to directional end across RTL and LTR',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final actions = [
        StudioBottomAction(
          label: 'بازگشت',
          tooltip: 'بازگشت',
          icon: Icons.arrow_back_rounded,
          onPressed: () {},
        ),
        StudioBottomAction(
          label: 'انصراف',
          tooltip: 'انصراف',
          icon: Icons.close_rounded,
          onPressed: () {},
        ),
        StudioBottomAction(
          label: 'ذخیره',
          tooltip: 'ذخیره تغییرات',
          icon: Icons.save_outlined,
          onPressed: () {},
          variant: StudioActionVariant.primary,
        ),
      ];

      // RTL (Persian): trailing action 'ذخیره' sits flush toward the left edge.
      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              bottomNavigationBar: StudioBottomBarContainer(actions: actions),
            ),
          ),
        ),
      );
      expect(tester.getTopLeft(find.text('ذخیره')).dx, lessThan(300));
      expect(tester.getTopRight(find.text('بازگشت')).dx, lessThan(600));

      // LTR (English): trailing action 'ذخیره' sits flush toward the right edge.
      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Directionality(
            textDirection: TextDirection.ltr,
            child: Scaffold(
              bottomNavigationBar: StudioBottomBarContainer(actions: actions),
            ),
          ),
        ),
      );
      expect(tester.getTopRight(find.text('ذخیره')).dx, greaterThan(980));

      // Mobile view switches cleanly to icon-only framed controls.
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpWidget(
        MaterialApp(
          theme: StudioTheme.light(),
          home: Scaffold(
            bottomNavigationBar: StudioBottomBarContainer(actions: actions),
          ),
        ),
      );
      expect(find.text('بازگشت'), findsNothing);
      expect(find.bySubtype<IconButton>(), findsNWidgets(3));
    });
  });
}
