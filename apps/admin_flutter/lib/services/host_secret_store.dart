import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract interface class HostSecretStore {
  Future<String?> readSecret(String key);
  Future<void> writeSecret(String key, String value);
  Future<void> deleteSecret(String key);
}

/// Uses Android Keystore AES-GCM on Android (via existing platform channel) and
/// in-memory storage on Web/other native platforms so sensitive credentials never
/// touch plaintext browser storage.
class PlatformHostSecretStore implements HostSecretStore {
  static const _channel = MethodChannel('com.asanstudio/cloudflare_oauth');
  final Map<String, String> _memory = {};

  bool get _useAndroidKeystore =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<String?> readSecret(String key) async {
    if (_useAndroidKeystore) {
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
    if (_useAndroidKeystore) {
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
    _memory.remove(key);
    if (_useAndroidKeystore) {
      try {
        await _channel.invokeMethod<void>('secure.delete', {'key': key});
      } on MissingPluginException {
        // Ignore when running inside unit tests without Android host.
      }
    }
  }
}
