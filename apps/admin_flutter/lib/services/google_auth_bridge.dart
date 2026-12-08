import 'google_auth_bridge_stub.dart'
    if (dart.library.js_interop) 'google_auth_bridge_web.dart'
    as impl;

class GoogleAuthResult {
  final String? email;
  final String? displayName;
  final bool cancelled;
  final String? error;

  const GoogleAuthResult({
    this.email,
    this.displayName,
    this.cancelled = false,
    this.error,
  });

  bool get isSuccess =>
      email != null && email!.trim().isNotEmpty && !cancelled && error == null;
}

/// Optional test hook so widget tests can exercise the real sign-in dialog
/// button without launching a live browser OAuth popup.
Future<GoogleAuthResult> Function()? debugOverrideGoogleSignIn;
Future<void> Function()? debugOverrideGoogleSignOut;

Future<GoogleAuthResult> signInWithGooglePopup() async {
  final override = debugOverrideGoogleSignIn;
  if (override != null) return override();
  return impl.signInWithGooglePopupImpl();
}

Future<void> signOutGoogleSession() async {
  final override = debugOverrideGoogleSignOut;
  if (override != null) {
    await override();
    return;
  }
  await impl.signOutGoogleSessionImpl();
}
