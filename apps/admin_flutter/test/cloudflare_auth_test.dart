import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:asan_studio/services/cloudflare_auth.dart';
import 'package:asan_studio/services/host_secret_store.dart';

class _FakeSecretStore implements HostSecretStore {
  final Map<String, String> values = {};

  @override
  Future<String?> readSecret(String key) async => values[key];

  @override
  Future<void> writeSecret(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> deleteSecret(String key) async {
    values.remove(key);
  }
}

void main() {
  group('CloudflareTokenSession', () {
    test('stores the trimmed API token and returns it as api_token', () async {
      final store = _FakeSecretStore();
      final auth = CloudflareTokenSession(secretStore: store);

      expect(auth.authMode, isNull);
      expect(await auth.accessToken(), isNull);

      await auth.setApiToken('  cf-token-abc  ');
      expect(store.values['cloudflare.api.token'], 'cf-token-abc');
      expect(auth.authMode, 'api_token');
      expect(await auth.accessToken(), 'cf-token-abc');

      // A fresh session over the same store restores the token.
      final restored = CloudflareTokenSession(secretStore: store);
      expect(await restored.accessToken(), 'cf-token-abc');
      expect(restored.authMode, 'api_token');
    });

    test('rejects an empty token without storing anything', () async {
      final store = _FakeSecretStore();
      final auth = CloudflareTokenSession(secretStore: store);

      await expectLater(auth.setApiToken('   '), throwsA(isA<Exception>()));
      expect(store.values, isEmpty);
      expect(auth.authMode, isNull);
      expect(await auth.accessToken(), isNull);
    });

    test('accessToken returns null for a blank stored value', () async {
      final store = _FakeSecretStore()..values['cloudflare.api.token'] = '  ';
      final auth = CloudflareTokenSession(secretStore: store);

      expect(await auth.accessToken(), isNull);
      expect(auth.authMode, isNull);
    });

    test('disconnect clears token, preferences, and legacy OAuth keys', () async {
      final store = _FakeSecretStore();
      final auth = CloudflareTokenSession(secretStore: store);
      await auth.setApiToken('cf-token-abc');
      await auth.writePreference('account', 'account-1');
      await auth.writePreference('project', 'demo-site');
      // Material written by the removed OAuth flow must not survive.
      store.values['cloudflare.oauth.session'] = '{"access_token":"old"}';
      store.values['cloudflare.oauth.pending'] = '{"state":"old"}';

      await auth.disconnect();

      expect(store.values, isEmpty);
      expect(auth.authMode, isNull);
      expect(await auth.accessToken(), isNull);
      expect(await auth.readPreference('account'), isNull);
      expect(await auth.readPreference('project'), isNull);
    });

    test('setApiToken replaces the token and drops legacy OAuth keys', () async {
      final store = _FakeSecretStore()
        ..values['cloudflare.oauth.session'] = '{"access_token":"old"}'
        ..values['cloudflare.oauth.pending'] = '{"state":"old"}';
      final auth = CloudflareTokenSession(secretStore: store);

      await auth.setApiToken('cf-token-xyz');

      expect(await auth.accessToken(), 'cf-token-xyz');
      expect(store.values.keys, ['cloudflare.api.token']);
    });

    test('preferences persist per key in the secret store', () async {
      final store = _FakeSecretStore();
      final auth = CloudflareTokenSession(secretStore: store);

      await auth.writePreference('account', 'account-9');
      await auth.writePreference('project', 'my-site');

      expect(store.values['cloudflare.preference.account'], 'account-9');
      expect(store.values['cloudflare.preference.project'], 'my-site');
      expect(await auth.readPreference('account'), 'account-9');
      expect(await auth.readPreference('project'), 'my-site');
      expect(await auth.readPreference('missing'), isNull);
    });
  });

  group('PlatformHostSecretStore native routing', () {
    for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
      test('token and preferences round-trip via secure.* on $platform', () async {
        TestWidgetsFlutterBinding.ensureInitialized();
        const channel = MethodChannel('com.asanstudio/cloudflare_oauth');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        final calls = <MethodCall>[];
        final nativeSecrets = <String, String>{};

        messenger.setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          final args = call.arguments as Map? ?? const {};
          switch (call.method) {
            case 'secure.write':
              nativeSecrets[args['key'] as String] = args['value'] as String;
              return null;
            case 'secure.read':
              return nativeSecrets[args['key'] as String];
            case 'secure.delete':
              nativeSecrets.remove(args['key'] as String);
              return null;
            default:
              return null;
          }
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        debugDefaultTargetPlatformOverride = platform;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);

        final auth = CloudflareTokenSession(secretStore: PlatformHostSecretStore());
        await auth.setApiToken('cf-native-token');
        await auth.writePreference('account', 'account-1');

        expect(nativeSecrets['cloudflare.api.token'], 'cf-native-token');
        expect(
          nativeSecrets['cloudflare.preference.account'],
          'account-1',
        );
        expect(await auth.accessToken(), 'cf-native-token');
        expect(await auth.readPreference('account'), 'account-1');

        await auth.disconnect();
        expect(nativeSecrets, isEmpty);
        expect(await auth.accessToken(), isNull);
        expect(
          calls.map((c) => c.method),
          containsAll([
            'secure.write',
            'secure.write',
            'secure.read',
            'secure.read',
            'secure.delete',
            'secure.delete',
            'secure.delete',
            'secure.delete',
            'secure.read',
          ]),
        );
        expect(calls.every((c) => c.method.startsWith('secure.')), isTrue);
      });
    }
  });
}
