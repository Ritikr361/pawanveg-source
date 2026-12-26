import Flutter
import UIKit
import GoogleMaps
import Photos

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Google Maps ki iOS key Info.plist ke "GMSApiKey" se aati hai.
    // Khaali/placeholder ho to bhi app nahi tootega — bas map khaali dikhega.
    let mapsKey = (Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String) ?? ""
    GMSServices.provideAPIKey(mapsKey.isEmpty ? "MAPS_KEY_MISSING" : mapsKey)

    // App khuli ho tab bhi naye order ka notification dikhe (flutter_local_notifications)
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate

    GeneratedPluginRegistrant.register(with: self)

    // Dart ka `image_saver` channel (lib/widget/image_saver.dart) — QR/photo gallery mein save
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "image_saver", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { [weak self] (call, result) in
        if call.method == "saveImage" {
          guard let args = call.arguments as? [String: Any],
                let filePath = args["filePath"] as? String else {
            result(FlutterError(code: "INVALID_PATH", message: "File path is null", details: nil))
            return
          }
          self?.saveImageToGallery(filePath: filePath, result: result)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func saveImageToGallery(filePath: String, result: @escaping FlutterResult) {
    if let image = UIImage(contentsOfFile: filePath) {
      UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
      result(true)
    } else {
      result(FlutterError(code: "SAVE_FAILED", message: "Failed to save image", details: nil))
    }
  }
}
