import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    for activity in connectionOptions.userActivities {
      if activity.activityType == NSUserActivityTypeBrowsingWeb,
         let url = activity.webpageURL {
        _ = AppDelegate.sharedOAuthBridge.handleIncomingUrl(url)
      }
    }
    for urlContext in connectionOptions.urlContexts {
      _ = AppDelegate.sharedOAuthBridge.handleIncomingUrl(urlContext.url)
    }
  }

  override func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
    if userActivity.activityType == NSUserActivityTypeBrowsingWeb,
       let url = userActivity.webpageURL,
       AppDelegate.sharedOAuthBridge.handleIncomingUrl(url) {
      return
    }
    super.scene(scene, continue: userActivity)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    for context in URLContexts {
      if AppDelegate.sharedOAuthBridge.handleIncomingUrl(context.url) {
        return
      }
    }
    super.scene(scene, openURLContexts: URLContexts)
  }
}
