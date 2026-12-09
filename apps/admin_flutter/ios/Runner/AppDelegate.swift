import AuthenticationServices
import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  static let sharedOAuthBridge = CloudflareOAuthIOSBridge()
  static let sharedGitHubOAuthBridge = GitHubOAuthIOSBridge()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      _ = AppDelegate.sharedGitHubOAuthBridge.handleIncomingUrl(url)
      _ = AppDelegate.sharedOAuthBridge.handleIncomingUrl(url)
    }
    if let userActivityDict = launchOptions?[.userActivityDictionary] as? [AnyHashable: Any],
       let activity = userActivityDict["UIApplicationLaunchOptionsUserActivityKey"] as? NSUserActivity,
       let webpageURL = activity.webpageURL {
      _ = AppDelegate.sharedOAuthBridge.handleIncomingUrl(webpageURL)
      _ = AppDelegate.sharedGitHubOAuthBridge.handleIncomingUrl(webpageURL)
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CloudflareOAuthIOSBridge") {
      AppDelegate.sharedOAuthBridge.bind(messenger: registrar.messenger())
    }
    if let ghRegistrar = engineBridge.pluginRegistry.registrar(forPlugin: "GitHubOAuthIOSBridge") {
      AppDelegate.sharedGitHubOAuthBridge.bind(messenger: ghRegistrar.messenger())
    }
  }

  override func application(
    _ application: UIApplication,
    continue userActivity: NSUserActivity,
    restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
  ) -> Bool {
    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
       let url = userActivity.webpageURL,
       (AppDelegate.sharedOAuthBridge.handleIncomingUrl(url) ||
        AppDelegate.sharedGitHubOAuthBridge.handleIncomingUrl(url)) {
      return true
    }
    return super.application(
      application,
      continue: userActivity,
      restorationHandler: restorationHandler
    )
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    if AppDelegate.sharedGitHubOAuthBridge.handleIncomingUrl(url) ||
       AppDelegate.sharedOAuthBridge.handleIncomingUrl(url) {
      return true
    }
    return super.application(app, open: url, options: options)
  }
}

final class CloudflareOAuthIOSBridge: NSObject, ASWebAuthenticationPresentationContextProviding {
  private let channelName = "com.asanstudio/cloudflare_oauth"
  private let keychainService = "com.asanstudio.cloudflare_oauth"
  private var channel: FlutterMethodChannel?
  private var authSession: ASWebAuthenticationSession?
  private var pendingResult: FlutterResult?
  private var pendingCallback: String?
  private var awaitingResume = false
  private var becomeActiveObserver: NSObjectProtocol?

  func bind(messenger: FlutterBinaryMessenger) {
    let methodChannel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel = methodChannel
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
    if becomeActiveObserver == nil {
      becomeActiveObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.handleApplicationDidBecomeActive()
      }
    }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if let keyWindow = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) {
      return keyWindow
    }
    if let firstWindow = scenes.flatMap({ $0.windows }).first {
      return firstWindow
    }
    return ASPresentationAnchor()
  }

  func handleIncomingUrl(_ url: URL) -> Bool {
    guard isOAuthCallback(url) else { return false }
    let rawUrl = url.absoluteString
    awaitingResume = false
    if let result = pendingResult {
      pendingResult = nil
      pendingCallback = nil
      authSession?.cancel()
      authSession = nil
      DispatchQueue.main.async {
        result(rawUrl)
      }
    } else {
      pendingCallback = rawUrl
      DispatchQueue.main.async { [weak self] in
        self?.channel?.invokeMethod("oauth.onCallback", arguments: rawUrl)
      }
    }
    return true
  }

  private func handleApplicationDidBecomeActive() {
    guard awaitingResume, pendingResult != nil else { return }
    awaitingResume = false
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
      guard let self = self, let result = self.pendingResult, self.pendingCallback == nil else {
        return
      }
      self.pendingResult = nil
      result(nil)
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "secure.read":
      guard let key = args["key"] as? String, !key.isEmpty else {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: "Missing secure-storage key", details: nil))
        return
      }
      do {
        result(try readKeychain(key: key))
      } catch {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: error.localizedDescription, details: nil))
      }

    case "secure.write":
      guard let key = args["key"] as? String, !key.isEmpty,
            let value = args["value"] as? String else {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: "Missing secure-storage key or value", details: nil))
        return
      }
      do {
        try writeKeychain(key: key, value: value)
        result(nil)
      } catch {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: error.localizedDescription, details: nil))
      }

    case "secure.delete":
      guard let key = args["key"] as? String, !key.isEmpty else {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: "Missing secure-storage key", details: nil))
        return
      }
      deleteKeychain(key: key)
      result(nil)

    case "oauth.launch":
      guard let rawUrl = args["url"] as? String,
            let authUri = URL(string: rawUrl),
            authUri.scheme == "https",
            authUri.host == "dash.cloudflare.com" else {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: "Unexpected OAuth authorization URL", details: nil))
        return
      }
      guard let components = URLComponents(url: authUri, resolvingAgainstBaseURL: false),
            let redirectParam = components.queryItems?.first(where: { $0.name == "redirect_uri" })?.value,
            let redirectUri = URL(string: redirectParam),
            isOAuthCallback(redirectUri) else {
        result(FlutterError(code: "CLOUDFLARE_OAUTH_ERROR", message: "OAuth callback does not match the verified app host", details: nil))
        return
      }

      pendingCallback = nil
      pendingResult = result
      launchSession(authUri: authUri, redirectHost: configuredRedirectHost())

    case "oauth.cancel":
      awaitingResume = false
      authSession?.cancel()
      authSession = nil
      if let resultToFinish = pendingResult {
        pendingResult = nil
        resultToFinish(nil)
      }
      result(nil)

    case "oauth.takeCallback":
      let callback = pendingCallback
      pendingCallback = nil
      if let callback = callback, let uri = URL(string: callback), isOAuthCallback(uri) {
        result(callback)
      } else {
        result(nil)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func launchSession(authUri: URL, redirectHost: String) {
    if #available(iOS 17.4, *) {
      let callback = ASWebAuthenticationSession.Callback.https(
        host: redirectHost,
        path: "/oauth/callback"
      )
      let session = ASWebAuthenticationSession(
        url: authUri,
        callback: callback
      ) { [weak self] callbackURL, _ in
        guard let self = self else { return }
        self.authSession = nil
        let finishedResult = self.pendingResult
        self.pendingResult = nil
        if let callbackURL = callbackURL, self.isOAuthCallback(callbackURL) {
          finishedResult?(callbackURL.absoluteString)
        } else if let universalCallback = self.pendingCallback {
          self.pendingCallback = nil
          finishedResult?(universalCallback)
        } else {
          finishedResult?(nil)
        }
      }
      session.presentationContextProvider = self
      session.prefersEphemeralWebBrowserSession = false
      authSession = session
      if !session.start() {
        authSession = nil
        openInExternalBrowser(authUri)
      }
      return
    }
    openInExternalBrowser(authUri)
  }

  private func openInExternalBrowser(_ authUri: URL) {
    awaitingResume = true
    UIApplication.shared.open(authUri, options: [:]) { [weak self] success in
      guard let self = self, !success else { return }
      self.awaitingResume = false
      let finishedResult = self.pendingResult
      self.pendingResult = nil
      finishedResult?(FlutterError(
        code: "CLOUDFLARE_OAUTH_ERROR",
        message: "Could not launch Safari for Cloudflare login",
        details: nil
      ))
    }
  }

  private func configuredRedirectHost() -> String {
    let raw = (Bundle.main.object(forInfoDictionaryKey: "CloudflareOAuthRedirectHost") as? String ?? "")
      .trimmingCharacters(in: .whitespacesAndNewlines)
    if raw.isEmpty || raw.hasPrefix("$(") {
      return "asan-studio.raynab.ir"
    }
    return raw
  }

  private func isOAuthCallback(_ uri: URL) -> Bool {
    guard let scheme = uri.scheme?.lowercased(), scheme == "https",
          let host = uri.host?.lowercased(), host == configuredRedirectHost().lowercased(),
          uri.user == nil, uri.password == nil, uri.fragment == nil else {
      return false
    }
    if let port = uri.port, port != 443 {
      return false
    }
    return uri.path == "/oauth/callback" || uri.path == "/oauth/callback/"
  }

  private func readKeychain(key: String) throws -> String? {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    var item: CFTypeRef?
    let status = SecItemCopyMatching(query as CFDictionary, &item)
    if status == errSecItemNotFound {
      return nil
    }
    guard status == errSecSuccess, let data = item as? Data else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
    return String(data: data, encoding: .utf8)
  }

  private func writeKeychain(key: String, value: String) throws {
    let encoded = Data(value.utf8)
    let baseQuery: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    let updateAttributes: [String: Any] = [
      kSecValueData as String: encoded,
    ]
    let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttributes as CFDictionary)
    if updateStatus == errSecSuccess {
      return
    }
    var insertQuery = baseQuery
    insertQuery[kSecValueData as String] = encoded
    insertQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
    let addStatus = SecItemAdd(insertQuery as CFDictionary, nil)
    guard addStatus == errSecSuccess else {
      throw NSError(domain: NSOSStatusErrorDomain, code: Int(addStatus))
    }
  }

  private func deleteKeychain(key: String) {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: keychainService,
      kSecAttrAccount as String: key,
    ]
    SecItemDelete(query as CFDictionary)
  }
}

final class GitHubOAuthIOSBridge: NSObject, ASWebAuthenticationPresentationContextProviding {
  private let channelName = "com.asanstudio/github_oauth"
  private var channel: FlutterMethodChannel?
  private var authSession: ASWebAuthenticationSession?
  private var pendingResult: FlutterResult?
  private var pendingCallback: String?
  private var awaitingResume = false
  private var becomeActiveObserver: NSObjectProtocol?

  func bind(messenger: FlutterBinaryMessenger) {
    let methodChannel = FlutterMethodChannel(name: channelName, binaryMessenger: messenger)
    channel = methodChannel
    methodChannel.setMethodCallHandler { [weak self] call, result in
      self?.handleMethodCall(call, result: result)
    }
    if becomeActiveObserver == nil {
      becomeActiveObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.didBecomeActiveNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.handleApplicationDidBecomeActive()
      }
    }
  }

  func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    if let keyWindow = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow }) {
      return keyWindow
    }
    if let firstWindow = scenes.flatMap({ $0.windows }).first {
      return firstWindow
    }
    return ASPresentationAnchor()
  }

  func handleIncomingUrl(_ url: URL) -> Bool {
    guard isGitHubOAuthCallback(url) else { return false }
    let rawUrl = url.absoluteString
    awaitingResume = false
    if let result = pendingResult {
      pendingResult = nil
      pendingCallback = nil
      authSession?.cancel()
      authSession = nil
      DispatchQueue.main.async {
        result(rawUrl)
      }
    } else {
      pendingCallback = rawUrl
      DispatchQueue.main.async { [weak self] in
        self?.channel?.invokeMethod("oauth.onCallback", arguments: rawUrl)
      }
    }
    return true
  }

  private func handleApplicationDidBecomeActive() {
    guard awaitingResume, pendingResult != nil else { return }
    awaitingResume = false
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
      guard let self = self, let result = self.pendingResult, self.pendingCallback == nil else {
        return
      }
      self.pendingResult = nil
      result(nil)
    }
  }

  private func handleMethodCall(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "oauth.launch":
      guard let rawUrl = args["url"] as? String,
            let authUri = URL(string: rawUrl),
            authUri.scheme == "https",
            authUri.host == "github.com",
            authUri.path == "/login/oauth/authorize" else {
        result(FlutterError(code: "GITHUB_OAUTH_ERROR", message: "Unexpected GitHub OAuth URL", details: nil))
        return
      }
      guard let components = URLComponents(url: authUri, resolvingAgainstBaseURL: false),
            let redirectParam = components.queryItems?.first(where: { $0.name == "redirect_uri" })?.value,
            let redirectUri = URL(string: redirectParam),
            (redirectUri.scheme == "https" ||
             (redirectUri.scheme == "http" && (redirectUri.host == "localhost" || redirectUri.host == "127.0.0.1"))) else {
        result(FlutterError(code: "GITHUB_OAUTH_ERROR", message: "Invalid GitHub OAuth redirect_uri", details: nil))
        return
      }

      pendingCallback = nil
      pendingResult = result
      launchSession(authUri: authUri)

    case "oauth.cancel":
      awaitingResume = false
      authSession?.cancel()
      authSession = nil
      if let resultToFinish = pendingResult {
        pendingResult = nil
        resultToFinish(nil)
      }
      result(nil)

    case "oauth.takeCallback":
      let callback = pendingCallback
      pendingCallback = nil
      if let callback = callback, let uri = URL(string: callback), isGitHubOAuthCallback(uri) {
        result(callback)
      } else {
        result(nil)
      }

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func launchSession(authUri: URL) {
    let session = ASWebAuthenticationSession(
      url: authUri,
      callbackURLScheme: "asanstudio"
    ) { [weak self] callbackURL, _ in
      guard let self = self else { return }
      self.authSession = nil
      let finishedResult = self.pendingResult
      self.pendingResult = nil
      if let callbackURL = callbackURL, self.isGitHubOAuthCallback(callbackURL) {
        finishedResult?(callbackURL.absoluteString)
      } else if let pending = self.pendingCallback {
        self.pendingCallback = nil
        finishedResult?(pending)
      } else {
        finishedResult?(nil)
      }
    }
    session.presentationContextProvider = self
    session.prefersEphemeralWebBrowserSession = false
    authSession = session
    if !session.start() {
      authSession = nil
      openInExternalBrowser(authUri)
    }
  }

  private func openInExternalBrowser(_ authUri: URL) {
    awaitingResume = true
    UIApplication.shared.open(authUri, options: [:]) { [weak self] success in
      guard let self = self, !success else { return }
      self.awaitingResume = false
      let finishedResult = self.pendingResult
      self.pendingResult = nil
      finishedResult?(FlutterError(
        code: "GITHUB_OAUTH_ERROR",
        message: "Could not launch Safari for GitHub login",
        details: nil
      ))
    }
  }

  private func isGitHubOAuthCallback(_ uri: URL) -> Bool {
    guard let scheme = uri.scheme?.lowercased(), scheme == "asanstudio",
          let host = uri.host?.lowercased(), host == "github-oauth",
          uri.fragment == nil else {
      return false
    }
    return uri.path == "/callback" || uri.path == "/callback/"
  }
}
