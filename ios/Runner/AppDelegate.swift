import UIKit
import Flutter
import GoogleMaps
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {

    GMSServices.provideAPIKey("AIzaSyDAYO6R9fVnd-TlUOmgdzifvqwX9BanXzw")

    // Must be set before launch completes. Under UIScene, plugins register later;
    // with no delegate, firebase_messaging takes ownership and
    // flutter_local_notifications never receives its callbacks.
    UNUserNotificationCenter.current().delegate = self

    // Under UIScene, applicationDidBecomeActive is not called, so clear the
    // badge when a scene becomes active instead.
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(clearBadge),
      name: UIScene.didActivateNotification,
      object: nil
    )

    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  // Reset the app icon badge every time the app becomes active so a stale push
  // count does not linger after the user has opened the app.
  @objc private func clearBadge() {
    UNUserNotificationCenter.current().setBadgeCount(0)
  }
}
