# راهنمای ساخت، اجرا و انتشار کراس‌پلتفرم (Flutter / Dart، Go و Hugo)

این راهنما نحوهٔ اجرا، ساخت محلی و انتشار خودکار **آسان استودیو (Asan Studio)** را در چهار مسیر **اندروید (APK مستقل و آفلاین)**، **آیفون (iOS IPA)**، **دسکتاپ (Windows، macOS و Linux با باینری بومی Go + Hugo)** و **وب (Flutter Web)** توضیح می‌دهد. کل معماری به‌صورت بومی روی Dart، Go و Hugo اجرا می‌شود.

---

## ۱. پیش‌نیازهای توسعهٔ محلی

- **Flutter SDK `3.29+`** و **Dart SDK `3.5+`** برای اپلیکیشن موبایل، دسکتاپ و وب (`apps/admin_flutter`)
- **Go `1.23+`** و **Hugo** (در `PATH`) برای سرور اختیاری دسکتاپ (`apps/server_go` و قالب `apps/site`)

---

## ۲. ساخت و اجرای اپلیکیشن Flutter / Dart (موبایل، دسکتاپ و وب)

تمام منطق ویرایش محتوا، پردازش تصویر آفلاین (`OfflineMediaService`)، پیش‌نمایش زنده، تولید سایت استاتیک چندصفحه‌ای (`StaticSiteGenerator`) و بسته‌بندی استاندارد `.zip` (`PureDartZip`) به‌طور کامل در **Dart** پیاده‌سازی شده است و روی گوشی موبایل بدون هیچ سرور یا موتور جانبی کار می‌کند.

```bash
cd apps/admin_flutter
flutter pub get

# اجرای تست‌های واحد و ویجت Dart/Flutter
flutter analyze
flutter test

# ساخت فایل نصبی مستقل اندروید (APK)
dart run tool/configure_runners.dart android
flutter build apk --release
# خروجی: apps/admin_flutter/build/app/outputs/flutter-apk/app-release.apk

# ساخت نسخهٔ وب (برای سرو توسط سرور Go یا میزبانی مستقل)
dart run tool/configure_runners.dart web
flutter build web --release
```

### کارکرد ۱۰۰٪ آفلاین روی اندروید و iOS:
- قالب پیش‌فرض (**Atelier v1.0.0**)، ذخیرهٔ محلی پیش‌نویس‌ها (`SharedPreferences`)، مدیریت تصاویر (`OfflineMediaService`)، پیش‌نمایش زنده و تولید خروجی کامل `.zip` سایت استاتیک همگی به‌صورت بومی و آفلاین داخل اپلیکیشن Dart اجرا می‌شوند.
- نیازی به اینترنت، ترمینال یا هیچ سرور جانبی روی گوشی نیست؛ اتصال اینترنت فقط هنگام بارگذاری خروجی نهایی روی هاست مقصد لازم می‌شود.

---

## ۳. اجرای سرور محلی دسکتاپ با Go و Hugo (Windows / macOS / Linux)

برای استفاده روی رایانه‌های رومیزی همراه با ذخیره‌سازی مستقیم روی فایل‌های سیستم (`content/content.json`) و ساخت محلی با **Hugo**:

```bash
cd apps/server_go
go test ./...
go run ./cmd/studio
```

یا ساخت باینری اجرایی مستقل برای هر سیستم‌عامل:

```bash
cd apps/server_go
GOOS=linux GOARCH=amd64 go build -o asan-studio-linux-amd64 ./cmd/studio
GOOS=darwin GOARCH=arm64 go build -o asan-studio-darwin-arm64 ./cmd/studio
GOOS=windows GOARCH=amd64 go build -o asan-studio-windows-amd64.exe ./cmd/studio
```

سپس در مرورگر نشانی `http://localhost:3000` را باز کنید. سرور Go به‌صورت خودکار باندل `apps/admin_flutter/build/web`، فایل‌های `/media/`، `/branding/`، پیش‌نمایش `/preview/`، خروجی زیپ `/api/export/zip` و ساخت سایت با Hugo را ارائه می‌دهد.

---

## ۴. انتشار خودکار در GitHub Releases

ورک‌فلوهای `.github/workflows/ci.yml` و `.github/workflows/release.yml` به‌صورت کاملاً بومی (Go + Flutter/Dart + `librsvg2-bin`) اجرا می‌شوند و خروجی‌های زیر را همراه با `SHA256SUMS.txt` منتشر می‌کنند:

1. **`asan-studio.apk`**: اپلیکیشن مستقل و ۱۰۰٪ آفلاین اندروید (ساخته‌شده با JDK 17، Android SDK و Flutter، همراه با آیکون‌های وکتور `asan_studio_icon.svg`).
2. **`asan-studio-unsigned.ipa`**: خروجی iOS ساخته‌شده روی `macos-latest` با Flutter و Xcode.
3. **`asan-studio-web-<version>.tar.gz`**: باندل نهایی Flutter Web.
4. **`asan-studio-linux-amd64`، `asan-studio-darwin-arm64`، `asan-studio-windows-amd64.exe`**: باینری‌های بومی سرور دسکتاپ Go.

### روش‌های ایجاد Release جدید:
ابتدا مطمئن شوید در تنظیمات مخزن گیت‌هاب خود دسترسی زیر فعال است:
`Settings → Actions → General → Workflow permissions → Read and write permissions`

**روش اول (تگ نسخه — توصیه‌شده):**
```bash
git tag v1.0.0
git push origin v1.0.0
```

**روش دوم (اجرای دستی از داخل گیت‌هاب):**
در مخزن گیت‌هاب وارد تب **Actions** شوید، روی **Asan Studio Build & Release (Flutter Web/Android/iOS, Go, Hugo)** کلیک کنید و **Run workflow** را بزنید.

**روش سوم (خودکار با هر Push روی `main` یا `master`):**
ورک‌فلو نسخه را از فایل `apps/admin_flutter/pubspec.yaml` خوانده و ریلیز متناظر را به‌صورت خودکار می‌سازد یا به‌روزرسانی می‌کند.

### نکات امضای نهایی (Signing) موبایل:
- **اندروید**: برای امضای رسمی گوگل‌پلی می‌توان ۴ Secret زیر را در تنظیمات مخزن گیت‌هاب تنظیم کرد:
  `ANDROID_KEYSTORE_BASE64`، `ANDROID_KEYSTORE_PASSWORD`، `ANDROID_KEY_ALIAS`، `ANDROID_KEY_PASSWORD`.
- **iOS**: به‌طور پیش‌فرض فایل `asan-studio-unsigned.ipa` بدون نیاز به حساب پولی Apple Developer ساخته می‌شود تا برای بررسی یا Sideloading با ابزارهای Xcode قابل استفاده باشد.
