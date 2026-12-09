(function () {
  let _authPromise = null;
  let _cachedUser = null;

  async function initFirebaseAuth() {
    if (_authPromise) return _authPromise;
    _authPromise = (async () => {
      const cfgResp = await fetch('/firebase-applet-config.json', { cache: 'no-store' });
      if (!cfgResp.ok) {
        throw new Error('Google Sign-In configuration is unavailable on this server.');
      }
      const cfg = await cfgResp.json();
      if (!cfg || !cfg.apiKey || !cfg.authDomain) {
        throw new Error('Firebase OAuth configuration is incomplete.');
      }

      const [appMod, authMod] = await Promise.all([
        import('https://www.gstatic.com/firebasejs/11.6.0/firebase-app.js'),
        import('https://www.gstatic.com/firebasejs/11.6.0/firebase-auth.js'),
      ]);

      const app = appMod.getApps().length ? appMod.getApp() : appMod.initializeApp(cfg);
      const auth = authMod.getAuth(app);
      const provider = new authMod.GoogleAuthProvider();
      provider.addScope('https://www.googleapis.com/auth/userinfo.email');
      provider.addScope('https://www.googleapis.com/auth/userinfo.profile');
      provider.setCustomParameters({ prompt: 'select_account' });

      return { auth, authMod, provider };
    })().catch((err) => {
      _authPromise = null;
      throw err;
    });
    return _authPromise;
  }

  async function asanGoogleSignIn() {
    try {
      const { auth, authMod, provider } = await initFirebaseAuth();
      const result = await authMod.signInWithPopup(auth, provider);
      const user = result.user;
      const credential = authMod.GoogleAuthProvider.credentialFromResult(result);
      _cachedUser = {
        email: user?.email || '',
        displayName: user?.displayName || '',
        accessToken: credential?.accessToken || '',
      };
      return JSON.stringify({
        email: _cachedUser.email,
        displayName: _cachedUser.displayName,
        cancelled: false,
      });
    } catch (err) {
      const code = String(err?.code || '');
      if (
        code === 'auth/popup-closed-by-user' ||
        code === 'auth/cancelled-popup-request'
      ) {
        return JSON.stringify({ cancelled: true });
      }
      if (code === 'auth/popup-blocked') {
        return JSON.stringify({
          cancelled: false,
          error: 'Google Sign-In popup was blocked by your browser. Please allow popups for this site and try again.',
        });
      }
      if (code === 'auth/unauthorized-domain') {
        return JSON.stringify({
          cancelled: false,
          error: `This domain (${window.location.hostname}) is not authorized in Firebase Authentication yet. Authorize it in Firebase Auth > Settings > Authorized domains.`,
        });
      }
      return JSON.stringify({
        cancelled: false,
        error: err?.message ? String(err.message) : 'Google Sign-In failed.',
      });
    }
  }

  async function asanGoogleSignOut() {
    try {
      const { auth, authMod } = await initFirebaseAuth();
      _cachedUser = null;
      await authMod.signOut(auth);
      return JSON.stringify({ ok: true });
    } catch (err) {
      return JSON.stringify({ ok: false, error: String(err?.message || err) });
    }
  }

  globalThis.asanGoogleSignIn = asanGoogleSignIn;
  globalThis.asanGoogleSignOut = asanGoogleSignOut;
})();
