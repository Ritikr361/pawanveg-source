import Flutter
import UIKit
import UserNotifications
import GoogleMaps

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Google Maps ki iOS key. Android wali key (key.properties -> mapsApiKey)
    // par "Android apps" ki rok lagi hai, wo iPhone par nahi chalegi.
    // Cloud Console mein alag key banao, "iOS apps" rok + bundle id
    // com.pawanvegdriver.app, aur yahan daalo. Galat key par app tootegi nahi,
    // bas map khaali dikhega.
    GMSServices.provideAPIKey("YOUR_API_KEY_HERE")

    // App khuli ho tab bhi naye order ka notification dikhe
    // (flutter_local_notifications + firebase_messaging).
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
