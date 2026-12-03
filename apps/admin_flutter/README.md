# Asan Studio — Flutter Dashboard (`apps/admin_flutter`)

داشبورد مدیریت محتوای آفلاین‌محور (ساخته‌شده با Flutter و Dart) با پشتیبانی کامل از راست‌به‌چپ (RTL)، مدل دادهٔ یکپارچهٔ محتوا، ویرایشگر متن ساختاریافته (`flutter_quill`)، مدیریت رسانه‌های آفلاین، پیش‌نمایش محلی، سازندهٔ سایت استاتیک و خروجی `.zip` مستقل در Dart، و هماهنگی با سرور Go و Hugo.

## پیش‌نیازها

- Flutter SDK `>= 3.29.0`
- Dart SDK `>= 3.5.0`

## اجرا و ساخت

```bash
cd apps/admin_flutter
flutter pub get

# اجرای تست‌ها
flutter analyze
flutter test

# اجرای نسخهٔ وب روی مرورگر
flutter run -d chrome

# ساخت نسخهٔ وب (سرو خودکار توسط سرور Go روی پورت 3000)
dart run tool/configure_runners.dart web
flutter build web --release

# ساخت APK اندروید (شامل سازندهٔ مستقل سایت استاتیک و خروجی ZIP در Dart)
dart run tool/configure_runners.dart android
flutter build apk --release
```

پس از اجرای `flutter build web --release` در مسیر `apps/admin_flutter`، سرور Go (`apps/server_go`) به‌صورت خودکار خروجی `apps/admin_flutter/build/web` را سرو می‌کند. اپلیکیشن موبایل و دسکتاپ بدون نیاز به هیچ سرور جانبی به‌صورت مستقل سایت استاتیک و فایل `.zip` می‌سازند.

Standalone mode is the default. See the [local Hugo engine and optional sync instructions](../../README.md#3-experimental-local-hugo-engine) for Android and desktop packaging.

## Brand / UI

The application uses its own Material 3 identity (`lib/core/theme/studio_theme.dart`), independently of customer website themes. Editable vector assets are in `assets/branding/` (`asan_studio_icon.svg` and `asan_studio_logo.svg`), while `lib/widgets/asan_studio_logo.dart` paints the brand directly in Flutter. Android, Linux, and web launcher icons use the Asan Studio icon.

