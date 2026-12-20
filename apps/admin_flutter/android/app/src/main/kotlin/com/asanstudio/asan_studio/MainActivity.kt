package com.asanstudio.asan_studio

import android.content.Intent
import android.net.Uri
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

import android.os.Handler
import android.os.Looper

class MainActivity : FlutterActivity() {
    private val channelName = "com.asanstudio/cloudflare_oauth"
    private val githubChannelName = "com.asanstudio/github_oauth"
    private val keyAlias = "asan_studio_cloudflare_oauth"
    private val preferencesName = "cloudflare_oauth_secure"
    private var githubPendingCallback: String? = null
    private var githubAuthorizationResult: MethodChannel.Result? = null
    private var awaitingGitHubResume = false
    private val mainHandler = Handler(Looper.getMainLooper())
    private var oauthChannel: MethodChannel? = null
    private var githubOAuthChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        oauthChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        oauthChannel?.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "secure.read" -> {
                            val key = call.argument<String>("key")
                                ?: throw IllegalArgumentException("Missing secure-storage key")
                            result.success(readSecret(key))
                        }
                        "secure.write" -> {
                            val key = call.argument<String>("key")
                                ?: throw IllegalArgumentException("Missing secure-storage key")
                            val value = call.argument<String>("value")
                                ?: throw IllegalArgumentException("Missing secure-storage value")
                            writeSecret(key, value)
                            result.success(null)
                        }
                        "secure.delete" -> {
                            val key = call.argument<String>("key")
                                ?: throw IllegalArgumentException("Missing secure-storage key")
                            val committed = getSharedPreferences(preferencesName, MODE_PRIVATE)
                                .edit()
                                .remove(key)
                                .commit()
                            check(committed) { "Secure storage could not remove the value" }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("CLOUDFLARE_OAUTH_ERROR", error.message, null)
                }
            }

        githubOAuthChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, githubChannelName)
        githubOAuthChannel?.setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "oauth.launch" -> {
                            val url = call.argument<String>("url")
                                ?: throw IllegalArgumentException("Missing GitHub authorization URL")
                            val uri = Uri.parse(url)
                            if (uri.scheme != "https" ||
                                uri.host != "github.com" ||
                                uri.path != "/login/oauth/authorize"
                            ) {
                                throw IllegalArgumentException("Unexpected GitHub OAuth authorization URL")
                            }
                            val redirectParam = uri.getQueryParameter("redirect_uri")
                                ?.let { Uri.parse(it) }
                                ?: throw IllegalArgumentException("Missing GitHub OAuth redirect_uri")
                            val validScheme = redirectParam.scheme == "https" ||
                                (redirectParam.scheme == "http" &&
                                    (redirectParam.host == "localhost" || redirectParam.host == "127.0.0.1"))
                            if (!validScheme) {
                                throw IllegalArgumentException("Invalid GitHub OAuth redirect_uri")
                            }
                            githubPendingCallback = null
                            githubAuthorizationResult = result
                            awaitingGitHubResume = true
                            startActivity(Intent(Intent.ACTION_VIEW, uri))
                        }
                        "oauth.cancel" -> {
                            awaitingGitHubResume = false
                            githubAuthorizationResult?.success(null)
                            githubAuthorizationResult = null
                            result.success(null)
                        }
                        "oauth.takeCallback" -> {
                            val callback = githubPendingCallback ?: intent?.dataString
                            githubPendingCallback = null
                            if (callback != null && isGitHubOAuthCallback(Uri.parse(callback))) {
                                result.success(callback)
                            } else {
                                result.success(null)
                            }
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    if (call.method == "oauth.launch") {
                        awaitingGitHubResume = false
                        githubAuthorizationResult = null
                    }
                    result.error("GITHUB_OAUTH_ERROR", error.message, null)
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val callbackUri = intent.data ?: return
        if (isGitHubOAuthCallback(callbackUri)) {
            awaitingGitHubResume = false
            val pendingResult = githubAuthorizationResult
            if (pendingResult != null) {
                githubPendingCallback = null
                githubAuthorizationResult = null
                pendingResult.success(callbackUri.toString())
            } else {
                val url = callbackUri.toString()
                githubPendingCallback = url
                mainHandler.post {
                    githubOAuthChannel?.invokeMethod("oauth.onCallback", url)
                }
            }
        }
    }

    override fun onResume() {
        super.onResume()
        if (awaitingGitHubResume && githubAuthorizationResult != null) {
            awaitingGitHubResume = false
            mainHandler.postDelayed({
                val pendingResult = githubAuthorizationResult
                if (pendingResult != null && githubPendingCallback == null) {
                    githubAuthorizationResult = null
                    pendingResult.success(null)
                }
            }, 900)
        }
    }

    private fun isGitHubOAuthCallback(uri: Uri): Boolean {
        val scheme = uri.scheme?.lowercase()
        val host = uri.host?.lowercase()
        val path = uri.path
        return scheme == "asanstudio" &&
            host == "github-oauth" &&
            uri.fragment.isNullOrEmpty() &&
            (path == "/callback" || path == "/callback/")
    }

    private fun readSecret(key: String): String? {
        val stored = getSharedPreferences(preferencesName, MODE_PRIVATE)
            .getString(key, null) ?: return null
        val decoded = Base64.decode(stored, Base64.NO_WRAP)
        val iv = decoded.copyOfRange(0, 12)
        val encrypted = decoded.copyOfRange(12, decoded.size)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, secretKey(), GCMParameterSpec(128, iv))
        return String(cipher.doFinal(encrypted), Charsets.UTF_8)
    }

    private fun writeSecret(key: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey())
        val encrypted = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val stored = cipher.iv + encrypted
        getSharedPreferences(preferencesName, MODE_PRIVATE)
            .edit()
            .putString(key, Base64.encodeToString(stored, Base64.NO_WRAP))
            .commit()
            .also { check(it) { "Secure storage could not save the value" } }
    }

    private fun secretKey(): SecretKey {
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val existing = keyStore.getKey(keyAlias, null) as? SecretKey
        if (existing != null) return existing
        val generator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore"
        )
        generator.init(
            KeyGenParameterSpec.Builder(
                keyAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build()
        )
        return generator.generateKey()
    }
}
