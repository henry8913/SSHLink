import Flutter
import UIKit

/// Receives `sshlink://` URLs from the scene delegate, App Intents and widget
/// taps, and forwards them to Flutter over the `sshlink/deep_links` channel.
final class DeepLinkPlugin: NSObject, FlutterPlugin {
  static let shared = DeepLinkPlugin()

  private var channel: FlutterMethodChannel?
  private var pendingLink: String?
  private var isReady = false
  private var lastLink: String?
  private var lastLinkTime: TimeInterval = 0

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sshlink/deep_links", binaryMessenger: registrar.messenger())
    shared.attach(channel)
    registrar.addMethodCallDelegate(shared, channel: channel)
  }

  private func attach(_ channel: FlutterMethodChannel) {
    self.channel = channel
    self.isReady = false
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "ready":
      isReady = true
      if let pending = pendingLink {
        pendingLink = nil
        channel?.invokeMethod("open", arguments: ["url": pending])
      }
      result(nil)
    case "getInitialLink":
      let link = pendingLink
      pendingLink = nil
      result(link)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// Called by the scene delegate (cold start and warm opens) and by the app
  /// delegate on platforms where scene lifecycle is not used.
  func receive(_ url: URL) {
    let value = url.absoluteString
    guard let scheme = url.scheme?.lowercased(), scheme == "sshlink" else { return }

    DispatchQueue.main.async {
      let now = Date().timeIntervalSince1970
      // Scene delegate and app delegate can both report the same URL.
      if value == self.lastLink, now - self.lastLinkTime < 1.0 {
        return
      }
      self.lastLink = value
      self.lastLinkTime = now

      guard self.isReady, let channel = self.channel else {
        self.pendingLink = value
        return
      }
      channel.invokeMethod("open", arguments: ["url": value])
    }
  }
}
