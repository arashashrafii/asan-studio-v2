import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'api_client.dart';

@JS('Object.is')
external bool _sameWindow(JSAny? source, web.Window popup);

final Map<String, String> _pendingSecrets = {};
web.Window? _ghAuthPopup;

void prepareGitHubAuthorization() {
  final existing = _ghAuthPopup;
  if (existing != null && !existing.closed) existing.close();
  _ghAuthPopup = web.window.open(
    'about:blank',
    'asan-studio-github-oauth',
    'popup,width=600,height=740,resizable,scrollbars',
  );
  if (_ghAuthPopup == null) {
    throw const ApiException(
      'GitHub sign-in popup was blocked. Please allow popups for this site and try again.',
    );
  }
}

Future<String?> readPendingGitHubSecret(String key) async =>
    _pendingSecrets[key];

Future<void> writePendingGitHubSecret(String key, String value) async {
  _pendingSecrets[key] = value;
}

Future<void> deletePendingGitHubSecret(String key) async {
  _pendingSecrets.remove(key);
}

void cancelGitHubAuthorization() {
  final existing = _ghAuthPopup;
  if (existing != null && !existing.closed) {
    existing.close();
  }
  _ghAuthPopup = null;
}

({String? sessionCode, String? state, String? error})? _parseGitHubCallback(
  JSAny? data,
) {
  try {
    final raw = (data as JSString).toDart;
    final payload = jsonDecode(raw);
    if (payload is Map<String, dynamic> &&
        payload['type'] == 'asan-github-oauth-callback') {
      return (
        sessionCode: payload['sessionCode'] as String?,
        state: payload['state'] as String?,
        error: payload['error'] as String?,
      );
    }
  } on Object {
    // Ignore unrelated postMessage or BroadcastChannel messages.
  }
  return null;
}

Future<String> launchGitHubAuthorization({
  required String authUrl,
  required String expectedState,
}) async {
  final popup = _ghAuthPopup;
  if (popup == null || popup.closed) {
    throw const ApiException(
      'GitHub sign-in popup was closed before authorization started.',
    );
  }

  final completer = Completer<String>();
  final redirectParam = Uri.tryParse(authUrl)?.queryParameters['redirect_uri'];
  final redirectUri = Uri.tryParse((redirectParam ?? '').trim());
  final expectedOrigin = (redirectUri != null &&
          (redirectUri.scheme == 'http' || redirectUri.scheme == 'https') &&
          redirectUri.host.isNotEmpty)
      ? redirectUri.origin
      : web.window.location.origin;

  void handleParsed(
    ({String? sessionCode, String? state, String? error}) parsed,
  ) {
    if (completer.isCompleted) return;
    if (parsed.state != null &&
        parsed.state!.isNotEmpty &&
        parsed.state != expectedState) {
      return;
    }
    final err = parsed.error?.trim();
    if (err != null && err.isNotEmpty) {
      completer.completeError(ApiException(err));
      return;
    }
    final code = parsed.sessionCode?.trim();
    if (code != null && code.isNotEmpty && parsed.state == expectedState) {
      final callbackUri = Uri(
        scheme: 'asanstudio',
        host: 'github-oauth',
        path: '/callback',
        queryParameters: {'sessionCode': code, 'state': expectedState},
      );
      completer.complete(callbackUri.toString());
    }
  }

  final listener = ((web.Event rawEvent) {
    final event = rawEvent as web.MessageEvent;
    if (completer.isCompleted ||
        event.origin != expectedOrigin ||
        !_sameWindow(event.source, popup)) {
      return;
    }
    final parsed = _parseGitHubCallback(event.data);
    if (parsed != null) handleParsed(parsed);
  }).toJS;
  web.window.addEventListener('message', listener);

  web.BroadcastChannel? channel;
  JSFunction? channelListener;
  if (expectedOrigin == web.window.location.origin) {
    try {
      channel = web.BroadcastChannel('asan-github-oauth');
      channelListener = ((web.Event rawEvent) {
        if (completer.isCompleted) return;
        final event = rawEvent as web.MessageEvent;
        final parsed = _parseGitHubCallback(event.data);
        if (parsed != null) {
          try {
            channel?.postMessage(
              jsonEncode({'type': 'asan-github-oauth-ack'}).toJS,
            );
          } on Object {
            // Ignore BroadcastChannel ack failures.
          }
          handleParsed(parsed);
        }
      }).toJS;
      channel.addEventListener('message', channelListener);
    } on Object {
      channel = null;
      channelListener = null;
    }
  }

  popup.location.href = authUrl;

  Timer? closeGracePeriod;
  final closeWatcher = Timer.periodic(const Duration(milliseconds: 500), (_) {
    if (popup.closed && !completer.isCompleted) {
      closeGracePeriod ??= Timer(const Duration(seconds: 2), () {
        if (!completer.isCompleted) {
          completer.completeError(
            const ApiException(
              'GitHub sign-in window was closed before completing authorization.',
            ),
          );
        }
      });
    }
  });

  try {
    return await completer.future.timeout(
      const Duration(minutes: 5),
      onTimeout: () => throw const ApiException(
        'GitHub sign-in timed out after 5 minutes. Please try again.',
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
    _ghAuthPopup = null;
  }
}
