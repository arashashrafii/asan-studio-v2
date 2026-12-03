void prepareAuthorization() {}

Future<String?> readSecret(String key) async => null;

Future<void> writeSecret(String key, String value) async {}

Future<void> deleteSecret(String key) async {}

Future<String> launchAuthorization(String url) async => throw UnsupportedError(
  'Cloudflare web OAuth is unavailable on this platform.',
);
