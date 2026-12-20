@TestOn('browser')
library;

import 'dart:convert';

import 'package:asan_studio/services/cloudflare_auth.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

void main() {
  test('loopback browser storage persists Cloudflare token and preferences', () async {
    const storageKey = 'asan-studio.remembered-host-connections';
    const githubKey = 'github.pages.token';
    final store = PlatformHostSecretStore();
    final auth = CloudflareTokenSession(secretStore: store);
    final isLoopback = ['localhost', '127.0.0.1', '::1'].contains(
      web.window.location.hostname,
    );
    discardSavedData();
    addTearDown(() async {
      discardSavedData();
      await store.deleteSecret(githubKey);
      await auth.disconnect();
    });

    await store.writeSecret(githubKey, 'example-github-token');
    await auth.setApiToken('cf-browser-token');
    await auth.writePreference('account', 'account-1');
    await auth.writePreference('project', 'demo-site');

    if (isLoopback) {
      final saved = jsonDecode(web.window.localStorage.getItem(storageKey)!);
      expect(saved, {
        githubKey: 'example-github-token',
        'cloudflare.api.token': 'cf-browser-token',
        'cloudflare.preference.account': 'account-1',
        'cloudflare.preference.project': 'demo-site',
      });
    }

    // A fresh session over the platform store restores the connection.
    final restored = CloudflareTokenSession(secretStore: PlatformHostSecretStore());
    expect(await restored.accessToken(), 'cf-browser-token');
    expect(restored.authMode, 'api_token');
    expect(await restored.readPreference('account'), 'account-1');
    expect(await restored.readPreference('project'), 'demo-site');

    await restored.disconnect();
    expect(await restored.accessToken(), isNull);
    expect(await restored.readPreference('account'), isNull);
    if (isLoopback) {
      final saved = jsonDecode(web.window.localStorage.getItem(storageKey)!);
      expect(saved, {githubKey: 'example-github-token'});
    }
  });
}

void discardSavedData() => web.window.localStorage.removeItem(
  'asan-studio.remembered-host-connections',
);
