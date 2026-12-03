import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

@JS('Object.is')
external bool _sameWindow(JSAny? source, web.Window popup);

final Map<String, String> _secrets = {};
web.Window? _authorizationPopup;

void prepareAuthorization() {
  final existing = _authorizationPopup;
  if (existing != null && !existing.closed) existing.close();
  _authorizationPopup = web.window.open(
    'about:blank',
    'asan-studio-cloudflare-oauth',
    'popup,width=560,height=760,resizable,scrollbars',
  );
  if (_authorizationPopup == null) {
    throw StateError(
      'پنجرهٔ ورود Cloudflare باز نشد. پنجره‌های بازشو را برای این سایت مجاز کنید و دوباره تلاش کنید.',
    );
  }
}

Future<String?> readSecret(String key) async => _secrets[key];

Future<void> writeSecret(String key, String value) async {
  _secrets[key] = value;
}

Future<void> deleteSecret(String key) async {
  _secrets.remove(key);
}

String? _extractCallbackUrl(JSAny? data) {
  try {
    final payload = jsonDecode((data as JSString).toDart);
    if (payload is Map<String, dynamic> &&
        payload['type'] == 'asan-cloudflare-oauth-callback' &&
        payload['callbackUrl'] is String) {
      return payload['callbackUrl'] as String;
    }
  } on Object {
    // Ignore unrelated or malformed postMessage traffic.
  }
  return null;
}

Future<String> launchAuthorization(String url) async {
  final popup = _authorizationPopup;
  if (popup == null || popup.closed) {
    throw StateError(
      'پنجرهٔ ورود Cloudflare بسته شد. دوباره روی Connect Cloudflare بزنید.',
    );
  }

  final completer = Completer<String>();
  final expectedOrigin = Uri.parse(
    Uri.parse(url).queryParameters['redirect_uri']!,
  ).origin;

  final listener = ((web.Event rawEvent) {
    final event = rawEvent as web.MessageEvent;
    if (completer.isCompleted ||
        event.origin != expectedOrigin ||
        !_sameWindow(event.source, popup)) {
      return;
    }
    final callbackUrl = _extractCallbackUrl(event.data);
    if (callbackUrl != null) {
      completer.complete(callbackUrl);
    }
  }).toJS;
  web.window.addEventListener('message', listener);

  web.BroadcastChannel? channel;
  JSFunction? channelListener;
  if (expectedOrigin == web.window.location.origin) {
    try {
      channel = web.BroadcastChannel('asan-cloudflare-oauth');
      channelListener = ((web.Event rawEvent) {
        if (completer.isCompleted) return;
        final event = rawEvent as web.MessageEvent;
        final callbackUrl = _extractCallbackUrl(event.data);
        if (callbackUrl != null) {
          try {
            channel?.postMessage(
              jsonEncode({'type': 'asan-cloudflare-oauth-ack'}).toJS,
            );
          } on Object {
            // Ignore BroadcastChannel ack failures.
          }
          completer.complete(callbackUrl);
        }
      }).toJS;
      channel.addEventListener('message', channelListener);
    } on Object {
      channel = null;
      channelListener = null;
    }
  }

  popup.location.href = url;

  Timer? closeGracePeriod;
  final closeWatcher = Timer.periodic(const Duration(milliseconds: 500), (_) {
    if (popup.closed && !completer.isCompleted) {
      // The deployed callback may close while its message is still queued.
      closeGracePeriod ??= Timer(const Duration(seconds: 2), () {
        if (!completer.isCompleted) {
          completer.completeError(
            StateError(
              'پنجرهٔ ورود Cloudflare بسته شد. اگر ورود را در مرورگر تأیید کرده‌اید، لینک صفحهٔ بازگشت را در کادر پایین وارد کنید یا دوباره تلاش کنید.',
            ),
          );
        }
      });
    }
  });

  try {
    return await completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => throw StateError(
        'ورود Cloudflare پس از پنج دقیقه پاسخی نداد؛ دوباره تلاش کنید یا لینک بازگشت را وارد نمایید.',
      ),
    );
  } finally {
    closeWatcher.cancel();
    closeGracePeriod?.cancel();
    web.window.removeEventListener('message', listener);
    if (channel != null) {
      if (channelListener != null) {
        channel.removeEventListener('message', channelListener);
      }
      channel.close();
    }
    if (!popup.closed) popup.close();
    _authorizationPopup = null;
  }
}
