import 'dart:convert';
import 'dart:io';

/// Pure-Dart replacement for legacy Node runner configuration scripts.
///
/// Usage:
///   dart run tool/configure_runners.dart web
///   dart run tool/configure_runners.dart android
///   dart run tool/configure_runners.dart ios
///   dart run tool/configure_runners.dart linux
///   dart run tool/configure_runners.dart windows
///   dart run tool/configure_runners.dart macos
Future<void> main(List<String> args) async {
  final target = args.isNotEmpty ? args.first : '';
  final appDir = Directory.current;

  switch (target) {
    case 'web':
      await _configureWeb(appDir);
      break;
    case 'android':
      await _configureAndroid(appDir);
      break;
    case 'ios':
      await _configureIos(appDir);
      break;
    case 'linux':
      await _configureLinux(appDir);
      break;
    case 'windows':
      await _configureWindows(appDir);
      break;
    case 'macos':
      await _configureMacos(appDir);
      break;
    default:
      stderr.writeln(
          'Usage: dart run tool/configure_runners.dart <web|android|ios|linux|windows|macos>');
      exitCode = 64;
  }
}

Future<void> _configureWeb(Directory appDir) async {
  final indexFile = File('${appDir.path}/web/index.html');
  if (!indexFile.existsSync()) {
    final result = await Process.run(
      'flutter',
      ['create', '--platforms=web', '--project-name', 'asan_studio', '.'],
      workingDirectory: appDir.path,
    );
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    if (result.exitCode != 0) {
      throw ProcessException('flutter', ['create'], 'Exit ${result.exitCode}', result.exitCode);
    }
  }

  var html = await indexFile.readAsString();
  html = html.replaceFirst(RegExp(r'<title>[^<]*</title>', caseSensitive: false), '<title>Asan Studio</title>');
  html = html.replaceFirst(
    RegExp(r'<meta\s+name="description"\s+content="[^"]*"\s*/?>', caseSensitive: false),
    '<meta name="description" content="Offline-first static website CMS, rich content editor, live site preview, and static ZIP builder powered by the Atelier v1.0.0 theme.">',
  );
  html = html.replaceFirstMapped(
    RegExp(r'(name="apple-mobile-web-app-title"\s+content=")[^"]*(")', caseSensitive: false),
    (m) => '${m.group(1)}Asan Studio${m.group(2)}',
  );
  await indexFile.writeAsString(html);

  final manifestFile = File('${appDir.path}/web/manifest.json');
  if (manifestFile.existsSync()) {
    final raw = await manifestFile.readAsString();
    final manifest = jsonDecode(raw) as Map<String, dynamic>;
    manifest['name'] = 'Asan Studio';
    manifest['short_name'] = 'Asan Studio';
    manifest['theme_color'] = '#254B3A';
    manifest['background_color'] = '#F7F5F1';
    await manifestFile.writeAsString('${const JsonEncoder.withIndent('    ').convert(manifest)}\n');
  }
}

Future<void> _configureAndroid(Directory appDir) async {
  final manifestFile = File('${appDir.path}/android/app/src/main/AndroidManifest.xml');
  if (!manifestFile.existsSync()) {
    final result = await Process.run(
      'flutter',
      ['create', '--platforms=android', '--org', 'com.asanstudio', '--project-name', 'asan_studio', '.'],
      workingDirectory: appDir.path,
    );
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    if (result.exitCode != 0) {
      throw ProcessException('flutter', ['create'], 'Exit ${result.exitCode}', result.exitCode);
    }
  }

  var xml = await manifestFile.readAsString();
  if (!xml.contains('android.permission.INTERNET')) {
    xml = xml.replaceFirstMapped(
      RegExp(r'<manifest\b([^>]*)>'),
      (m) => '<manifest${m.group(1)}>\n    <uses-permission android:name="android.permission.INTERNET"/>',
    );
  }
  if (!xml.contains('android:usesCleartextTraffic=')) {
    xml = xml.replaceFirst('<application', '<application android:usesCleartextTraffic="true"');
  }
  xml = xml.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="Asan Studio"');
  await manifestFile.writeAsString(xml);

  final keystoreBase64 = (Platform.environment['ANDROID_KEYSTORE_BASE64'] ?? '').trim();
  if (keystoreBase64.isNotEmpty) {
    final keystoreFile = File('${appDir.path}/android/app/release-keystore.jks');
    await keystoreFile.writeAsBytes(base64Decode(keystoreBase64));
    final keyProps = [
      'storePassword=${Platform.environment['ANDROID_KEYSTORE_PASSWORD'] ?? ''}',
      'keyPassword=${Platform.environment['ANDROID_KEY_PASSWORD'] ?? ''}',
      'keyAlias=${Platform.environment['ANDROID_KEY_ALIAS'] ?? ''}',
      'storeFile=release-keystore.jks',
    ].join('\n');
    await File('${appDir.path}/android/key.properties').writeAsString('$keyProps\n');

    final ktsFile = File('${appDir.path}/android/app/build.gradle.kts');
    final groovyFile = File('${appDir.path}/android/app/build.gradle');
    if (ktsFile.existsSync()) {
      final src = await ktsFile.readAsString();
      if (!src.contains('key.properties')) {
        var patched = src;
        if (!patched.contains('java.util.Properties')) {
          patched = 'import java.io.FileInputStream\nimport java.util.Properties\n\n$patched';
        }
        patched = patched.replaceFirstMapped(
          RegExp(r'(\s*)buildTypes\s*\{'),
          (m) {
            final indent = m.group(1) ?? '\n';
            return '${indent}val keystoreProperties = Properties()'
                '${indent}val keystorePropertiesFile = rootProject.file("key.properties")'
                '${indent}if (keystorePropertiesFile.exists()) {'
                '$indent    keystoreProperties.load(FileInputStream(keystorePropertiesFile))'
                '$indent}'
                '${indent}signingConfigs {'
                '$indent    create("release") {'
                '$indent        keyAlias = keystoreProperties.getProperty("keyAlias")'
                '$indent        keyPassword = keystoreProperties.getProperty("keyPassword")'
                '$indent        storeFile = keystoreProperties.getProperty("storeFile")?.let { file(it) }'
                '$indent        storePassword = keystoreProperties.getProperty("storePassword")'
                '$indent    }'
                '$indent}'
                '${indent}buildTypes {';
          },
        );
        patched = patched.replaceFirst(
          RegExp(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)'),
          'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
        );
        await ktsFile.writeAsString(patched);
      }
    } else if (groovyFile.existsSync()) {
      final src = await groovyFile.readAsString();
      if (!src.contains('key.properties')) {
        var patched =
            "def keystoreProperties = new Properties()\ndef keystorePropertiesFile = rootProject.file('key.properties')\nif (keystorePropertiesFile.exists()) {\n    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))\n}\n\n$src";
        patched = patched.replaceFirstMapped(
          RegExp(r'(\s*)buildTypes\s*\{'),
          (m) {
            final indent = m.group(1) ?? '\n';
            return '${indent}signingConfigs {'
                '$indent    release {'
                "$indent        keyAlias keystoreProperties['keyAlias']"
                "$indent        keyPassword keystoreProperties['keyPassword']"
                "$indent        storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null"
                "$indent        storePassword keystoreProperties['storePassword']"
                '$indent    }'
                '$indent}'
                '${indent}buildTypes {';
          },
        );
        patched = patched.replaceFirst(
          RegExp(r'signingConfig\s*(?:=\s*)?signingConfigs\.debug'),
          'signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug',
        );
        await groovyFile.writeAsString(patched);
      }
    }
  }
}

Future<void> _configureIos(Directory appDir) async {
  final plistFile = File('${appDir.path}/ios/Runner/Info.plist');
  if (!plistFile.existsSync()) {
    final result = await Process.run(
      'flutter',
      ['create', '--platforms=ios', '--org', 'com.asanstudio', '--project-name', 'asan_studio', '.'],
      workingDirectory: appDir.path,
    );
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    if (result.exitCode != 0) {
      throw ProcessException('flutter', ['create'], 'Exit ${result.exitCode}', result.exitCode);
    }
  }

  final rawHost = (Platform.environment['CLOUDFLARE_OAUTH_REDIRECT_HOST'] ?? '').trim();
  final redirectHost = rawHost.isNotEmpty ? rawHost : 'asan-studio.raynab.ir';

  var plist = await plistFile.readAsString();
  plist = plist.replaceFirstMapped(
    RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
    (m) => '${m.group(1)}Asan Studio${m.group(2)}',
  );
  if (plist.contains('<key>CloudflareOAuthRedirectHost</key>')) {
    plist = plist.replaceFirstMapped(
      RegExp(r'(<key>CloudflareOAuthRedirectHost</key>\s*<string>)[^<]*(</string>)'),
      (m) => '${m.group(1)}$redirectHost${m.group(2)}',
    );
  } else {
    plist = plist.replaceFirst(
      '</dict>',
      '\t<key>CloudflareOAuthRedirectHost</key>\n\t<string>$redirectHost</string>\n</dict>',
    );
  }
  await plistFile.writeAsString(plist);

  final entitlementsFile = File('${appDir.path}/ios/Runner/Runner.entitlements');
  await entitlementsFile.writeAsString('''<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>com.apple.developer.associated-domains</key>
\t<array>
\t\t<string>applinks:$redirectHost</string>
\t</array>
</dict>
</plist>
''');
}

Future<void> _createPlatformIfMissing(Directory appDir, String platform) async {
  final marker = switch (platform) {
    'linux' => File('${appDir.path}/linux/CMakeLists.txt'),
    'windows' => File('${appDir.path}/windows/CMakeLists.txt'),
    'macos' => File('${appDir.path}/macos/Runner/Info.plist'),
    _ => null,
  };
  if (marker == null || marker.existsSync()) return;
  final result = await Process.run(
    'flutter',
    [
      'create',
      '--platforms=$platform',
      '--org',
      'com.asanstudio',
      '--project-name',
      'asan_studio',
      '.',
    ],
    workingDirectory: appDir.path,
  );
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) {
    throw ProcessException('flutter', ['create'], 'Exit ${result.exitCode}', result.exitCode);
  }
}

Future<void> _configureLinux(Directory appDir) async {
  await _createPlatformIfMissing(appDir, 'linux');
  final appFile = File('${appDir.path}/linux/runner/my_application.cc');
  if (!appFile.existsSync()) return;
  var source = await appFile.readAsString();
  source = source.replaceFirstMapped(
    RegExp(r'(gtk_window_set_title\s*\(\s*window\s*,\s*")[^"]*(")'),
    (m) => '${m.group(1)}Asan Studio${m.group(2)}',
  );
  source = source.replaceFirstMapped(
    RegExp(r'(gtk_header_bar_set_title\s*\(\s*header_bar\s*,\s*")[^"]*(")'),
    (m) => '${m.group(1)}Asan Studio${m.group(2)}',
  );
  await appFile.writeAsString(source);
}

Future<void> _configureWindows(Directory appDir) async {
  await _createPlatformIfMissing(appDir, 'windows');
  final mainFile = File('${appDir.path}/windows/runner/main.cpp');
  if (mainFile.existsSync()) {
    var source = await mainFile.readAsString();
    source = source.replaceFirstMapped(
      RegExp(r'(window\.Create\s*\(\s*L")[^"]*(")'),
      (m) => '${m.group(1)}Asan Studio${m.group(2)}',
    );
    await mainFile.writeAsString(source);
  }
  final rcFile = File('${appDir.path}/windows/runner/Runner.rc');
  if (rcFile.existsSync()) {
    var source = await rcFile.readAsString();
    for (final key in ['FileDescription', 'ProductName']) {
      source = source.replaceFirstMapped(
        RegExp(r'(VALUE\s+"' + key + r'"\s*,\s*")[^"]*(")'),
        (m) => '${m.group(1)}Asan Studio${m.group(2)}',
      );
    }
    await rcFile.writeAsString(source);
  }
}

Future<void> _configureMacos(Directory appDir) async {
  await _createPlatformIfMissing(appDir, 'macos');
  final plistFile = File('${appDir.path}/macos/Runner/Info.plist');
  if (!plistFile.existsSync()) return;
  var plist = await plistFile.readAsString();
  if (plist.contains('<key>CFBundleDisplayName</key>')) {
    plist = plist.replaceFirstMapped(
      RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
      (m) => '${m.group(1)}Asan Studio${m.group(2)}',
    );
  } else {
    plist = plist.replaceFirstMapped(
      RegExp(r'(<key>CFBundleName</key>\s*<string>[^<]*</string>)'),
      (m) => '${m.group(0)}\n\t<key>CFBundleDisplayName</key>\n\t<string>Asan Studio</string>',
    );
  }
  await plistFile.writeAsString(plist);
}
