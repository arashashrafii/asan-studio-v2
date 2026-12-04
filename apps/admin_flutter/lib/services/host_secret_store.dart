import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'browser_host_secrets_stub.dart'
    if (dart.library.js_interop) 'browser_host_secrets.dart'
    as browser;

abstract interface class HostSecretStore {
  Future<String?> readSecret(String key);
  Future<void> writeSecret(String key, String value);
  Future<void> deleteSecret(String key);
}

/// Uses Android Keystore AES-GCM on Android and iOS Keychain on iOS (via shared
/// platform channel), browser storage on local Web origins, and memory elsewhere.
class PlatformHostSecretStore implements HostSecretStore {
  static const _channel = MethodChannel('com.asanstudio/cloudflare_oauth');
  final Map<String, String> _memory = {};

  bool get _useNativeSecretStore =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<String?> readSecret(String key) async {
    if (kIsWeb) return browser.readHostSecret(key);
    if (_useNativeSecretStore) {
      try {
        return await _channel.invokeMethod<String>('secure.read', {'key': key});
      } on MissingPluginException {
        return _memory[key];
      }
    }
    return _memory[key];
  }

  @override
  Future<void> writeSecret(String key, String value) async {
    if (kIsWeb) return browser.writeHostSecret(key, value);
    if (_useNativeSecretStore) {
      try {
        await _channel.invokeMethod<void>('secure.write', {
          'key': key,
          'value': value,
        });
        return;
      } on MissingPluginException {
        _memory[key] = value;
        return;
      }
    }
    _memory[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    if (kIsWeb) return browser.deleteHostSecret(key);
    _memory.remove(key);
    if (_useNativeSecretStore) {
      try {
        await _channel.invokeMethod<void>('secure.delete', {'key': key});
      } on MissingPluginException {
        // Ignore when running inside unit tests without native host.
      }
    }
  }
}
