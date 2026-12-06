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
- قالب پیش‌فرض (**Atelier v1.0.0**)، ذخیرهٔ محلی پیش‌نویس‌ها (`SharedPreferences`)، مدیریت تصاویر (`OfflineMediaService`)، پیش‌نمایش زنده، ساخت با موتور Hugo و تولید خروجی کامل `.zip` سایت استاتیک همگی به‌صورت بومی و آفلاین داخل اپلیکیشن اجرا می‌شوند.
- توکن‌ها و نشست‌های OAuth روی اندروید با **Android Keystore AES-GCM** و روی iOS با **Keychain** رمزگذاری/نگهداری می‌شوند.
- نیازی به اینترنت یا سرور جانبی روی گوشی نیست؛ اتصال اینترنت فقط هنگام بارگذاری خروجی نهایی روی هاست مقصد لازم می‌شود.

### پیکربندی دامنه بازگشت OAuth (`asan-studio.raynab.ir`):
نشانی ثبت‌شده در Cloudflare برای وب، اندروید و iOS همان `https://asan-studio.raynab.ir/oauth/callback` است. هنگام انتشار، فایل `oauth/callback/index.html` را از باندل همان نسخه روی این دامنه منتشر کنید. در وب، کالبک به تب آغازکنندهٔ ورود برمی‌گردد و در صورت قطع ارتباط با پنجرهٔ بازشو، صفحهٔ کالبک امکان کپی نشانی برای تکمیل دستی در همان تب را فراهم می‌کند.

برای فعال شدن بازگشت مستقیم App Link (اندروید) و Universal Link (iOS) روی سرور Go میزبان `asan-studio.raynab.ir`، متغیرهای محیطی زیر را تنظیم کنید تا مسیرهای `/.well-known/assetlinks.json` و `/.well-known/apple-app-site-association` به‌صورت خودکار سرو شوند:
- `ANDROID_SHA256_FINGERPRINTS`: اثرانگشت SHA-256 گواهی امضای APK/AAB (قابل دریافت با `keytool -list -v -keystore release-keystore.jks`).
- `APPLE_APP_IDS`: شناسه `<TEAM_ID>.com.asanstudio.asanStudio` برای امضای iOS (اختیاری در حالت `ASWebAuthenticationSession` روی iOS 17.4+ و الزامی برای Universal Links).
- **شناسه‌های برنامه و نسخه‌گذاری:** اندروید (`applicationId`) و لینوکس (`APPLICATION_ID`) از `com.asanstudio.asan_studio` استفاده می‌کنند، اما شناسهٔ iOS طبق قرارداد پیش‌فرض Flutter و قوانین Apple بدون آندرلاین و به‌صورت `com.asanstudio.asanStudio` تنظیم شده است. نسخهٔ پایه در همه‌جا `1.0.0` است (`pubspec.yaml` با شمارهٔ بیلد `1.0.0+1` که در `version.json` به شکل `"version": "1.0.0"` و `"build_number": "1"` خروجی می‌گیرد و `package.json` مقدار `"1.0.0"` دارد؛ فایل `metadata.json` مربوط به تنظیمات محیط میزبان است و فیلد نسخه ندارد).

---

## ۳. اجرای میزبان وب و رلهٔ بدون حالت با Go و Hugo

برای میزبانی باندل Flutter Web همراه با رلهٔ بدون‌ذخیره برای محدودیت‌های CORS/TCP مرورگر:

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

---

## ۴. انتشار خودکار در GitHub Releases

ورک‌فلوهای `.github/workflows/ci.yml` و `.github/workflows/release.yml` به‌صورت کاملاً بومی (Go + Flutter/Dart + `librsvg2-bin`) اجرا می‌شوند و خروجی‌های زیر را همراه با `SHA256SUMS.txt` منتشر می‌کنند:

1. **`asan-studio.apk`**: اپلیکیشن مستقل و ۱۰۰٪ آفلاین اندروید (همراه با موتور بومی Hugo با `build_hugo_engine.sh android`).
2. **`asan-studio-unsigned.ipa`**: خروجی iOS ساخته‌شده روی `macos-latest` با Flutter، Xcode، پشتیبانی Keychain و `ASWebAuthenticationSession`.
3. **`asan-studio-web-<version>.tar.gz`**: باندل نهایی Flutter Web همراه با `engine.wasm`.

### روش‌های ایجاد Release جدید:
ابتدا مطمئن شوید در تنظیمات مخزن گیت‌هاب خود دسترسی زیر فعال است:
`Settings → Actions → General → Workflow permissions → Read and write permissions`

**روش اول (تگ نسخه — توصیه‌شده):**
```bash
git tag v1.0.0
git push origin v1.0.0
```

**روش دوم (اجرای دستی از داخل گیت‌هاب):**
در مخزن گیت‌هاب وارد تب **Actions** شوید، روی **Asan Studio Build & Release (Flutter Web/Android/iOS, Embedded Hugo)** کلیک کنید و **Run workflow** را بزنید.

### نکات امضای نهایی (Signing) موبایل:
- **اندروید**: برای امضای رسمی، ۴ Secret زیر را در تنظیمات مخزن گیت‌هاب تنظیم کنید:
  `ANDROID_KEYSTORE_BASE64`، `ANDROID_KEYSTORE_PASSWORD`، `ANDROID_KEY_ALIAS`، `ANDROID_KEY_PASSWORD`.
- **iOS**: به‌طور پیش‌فرض فایل `asan-studio-unsigned.ipa` بدون نیاز به حساب پولی Apple Developer ساخته می‌شود تا برای بررسی یا Sideloading با Xcode قابل استفاده باشد؛ همچنین در صورت استفاده از ورود با API Token کلودفلر، هیچ وابستگی به دامنهٔ بازگشت وجود ندارد.
