import 'dart:convert';
import 'dart:js_interop';
import 'google_auth_bridge.dart';

@JS('asanGoogleSignIn')
external JSPromise<JSString> _asanGoogleSignIn();

@JS('asanGoogleSignOut')
external JSPromise<JSString> _asanGoogleSignOut();

Future<GoogleAuthResult> signInWithGooglePopupImpl() async {
  try {
    final raw = (await _asanGoogleSignIn().toDart).toDart;
    final parsed = jsonDecode(raw) as Map<String, dynamic>;
    final cancelled = parsed['cancelled'] as bool? ?? false;
    final email = (parsed['email'] as String?)?.trim();
    final displayName = (parsed['displayName'] as String?)?.trim();
    final error = (parsed['error'] as String?)?.trim();
    return GoogleAuthResult(
      email: (email != null && email.isNotEmpty) ? email : null,
      displayName: (displayName != null && displayName.isNotEmpty)
          ? displayName
          : null,
      cancelled: cancelled,
      error: (error != null && error.isNotEmpty) ? error : null,
    );
  } catch (e) {
    return GoogleAuthResult(error: e.toString());
  }
}

Future<void> signOutGoogleSessionImpl() async {
  try {
    await _asanGoogleSignOut().toDart;
  } catch (_) {}
}
