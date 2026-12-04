@TestOn('browser')
library;

import 'dart:convert';

import 'package:asan_studio/services/cloudflare_oauth.dart';
import 'package:asan_studio/services/host_secret_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

void main() {
  test(
    'local browser restores connections and excludes pending OAuth',
    () async {
      const storageKey = 'asan-studio.remembered-host-connections';
      const githubKey = 'github.pages.token';
      const pendingKey = 'cloudflare.oauth.pending';
      const sessionKey = 'cloudflare.oauth.session';
      final store = PlatformHostSecretStore();
      final oauth = WebCloudflareOAuthBridge();
      discardSavedData();
      addTearDown(() async {
        discardSavedData();
        await store.deleteSecret(githubKey);
        await oauth.deleteSecret(pendingKey);
        await oauth.deleteSecret(sessionKey);
      });

      await store.writeSecret(githubKey, 'example-github-token');
      await oauth.writeSecret(pendingKey, 'example-pending-state');
      await oauth.writeSecret(sessionKey, 'example-oauth-session');
      final saved = jsonDecode(web.window.localStorage.getItem(storageKey)!);
      expect(saved, {
        githubKey: 'example-github-token',
        sessionKey: 'example-oauth-session',
      });
      expect(await oauth.readSecret(pendingKey), 'example-pending-state');

      web.window.localStorage.setItem(
        storageKey,
        jsonEncode({sessionKey: 'updated-session'}),
      );
      expect(await oauth.readSecret(sessionKey), 'updated-session');
      await oauth.deleteSecret(sessionKey);
      expect(web.window.localStorage.getItem(storageKey), isNull);
      expect(await oauth.readSecret(sessionKey), isNull);
    },
  );
}

void discardSavedData() => web.window.localStorage.removeItem(
  'asan-studio.remembered-host-connections',
);
