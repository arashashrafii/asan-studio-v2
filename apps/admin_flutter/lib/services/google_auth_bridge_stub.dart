import 'google_auth_bridge.dart';

Future<GoogleAuthResult> signInWithGooglePopupImpl() async {
  return const GoogleAuthResult(
    error: 'Google Sign-In popup is only available in browser web builds.',
  );
}

Future<void> signOutGoogleSessionImpl() async {}
