import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if #available(iOS 10.0, *) {
      UNUserNotificationCenter.current().delegate = self
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  override func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    DeepLinkPlugin.shared.receive(url)
    return super.application(app, open: url, options: options)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "NativeEditMenu") {
      NativeEditMenuPlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SystemSettings") {
      SystemSettingsPlugin.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "DeepLinks") {
      DeepLinkPlugin.register(with: registrar)
    }
    if #available(iOS 16.2, *),
      let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivity") {
      LiveActivityPlugin.register(with: registrar)
    }
  }
}

/// Presents the system edit menu (Copy / Paste / Select All) for the terminal,
/// which draws its text on a canvas and therefore cannot use UITextView's menu.
final class NativeEditMenuPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sshlink/native_edit_menu", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(NativeEditMenuPlugin(channel: channel), channel: channel)
  }

  private let channel: FlutterMethodChannel

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "show" else {
      result(FlutterMethodNotImplemented)
      return
    }
    let args = call.arguments as? [String: Any] ?? [:]
    let x = (args["x"] as? NSNumber)?.doubleValue ?? 0
    let y = (args["y"] as? NSNumber)?.doubleValue ?? 0
    let hasSelection = (args["hasSelection"] as? Bool) ?? false
    let selectionText = (args["selectionText"] as? String) ?? ""

    if #available(iOS 16.0, *) {
      NativeEditMenuPresenter.shared.present(
        at: CGPoint(x: x, y: y),
        hasSelection: hasSelection,
        selectionText: selectionText
      ) { [weak self] action, text in
        self?.channel.invokeMethod("action", arguments: ["action": action, "text": text ?? ""])
      }
      result(true)
    } else {
      result(false)
    }
  }
}

@available(iOS 16.0, *)
final class NativeEditMenuPresenter: NSObject, UIEditMenuInteractionDelegate {
  static let shared = NativeEditMenuPresenter()

  private var interaction: UIEditMenuInteraction?
  private var overlay: UIView?
  private var hasSelection = false
  private var selectionText = ""
  private var onAction: ((String, String?) -> Void)?

  func present(
    at point: CGPoint,
    hasSelection: Bool,
    selectionText: String,
    onAction: @escaping (String, String?) -> Void
  ) {
    dismiss()
    guard let window = Self.keyWindow() else { return }
    self.hasSelection = hasSelection
    self.selectionText = selectionText
    self.onAction = onAction

    let overlay = UIView(frame: window.bounds)
    overlay.backgroundColor = .clear
    overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    window.addSubview(overlay)

    let interaction = UIEditMenuInteraction(delegate: self)
    overlay.addInteraction(interaction)
    self.overlay = overlay
    self.interaction = interaction
    interaction.presentEditMenu(
      with: UIEditMenuConfiguration(identifier: nil, sourcePoint: point)
    )
  }

  private static func keyWindow() -> UIWindow? {
    for scene in UIApplication.shared.connectedScenes {
      guard let windowScene = scene as? UIWindowScene else { continue }
      if let key = windowScene.windows.first(where: { $0.isKeyWindow }) {
        return key
      }
    }
    for scene in UIApplication.shared.connectedScenes {
      if let window = (scene as? UIWindowScene)?.windows.first {
        return window
      }
    }
    return nil
  }

  func editMenuInteraction(
    _ interaction: UIEditMenuInteraction,
    menuFor configuration: UIEditMenuConfiguration,
    suggestedActions: [UIMenuElement]
  ) -> UIMenu? {
    var actions: [UIMenuElement] = []
    if hasSelection {
      actions.append(UIAction(title: "Copy", image: UIImage(systemName: "doc.on.doc")) { [weak self] _ in
        self?.fire("copy", nil)
      })
      if !selectionText.isEmpty {
        actions.append(UIAction(title: "Share", image: UIImage(systemName: "square.and.arrow.up")) { [weak self] _ in
          self?.share()
        })
      }
    }
    actions.append(UIAction(title: "Paste", image: UIImage(systemName: "doc.on.clipboard")) { [weak self] _ in
      self?.fire("paste", UIPasteboard.general.string)
    })
    actions.append(UIAction(title: "Select All", image: UIImage(systemName: "selection.pin.in.out")) { [weak self] _ in
      self?.fire("selectAll", nil)
    })
    return UIMenu(children: actions)
  }

  func editMenuInteraction(
    _ interaction: UIEditMenuInteraction,
    willDismissMenuForConfiguration configuration: UIEditMenuConfiguration,
    animator: UIEditMenuInteractionAnimating?
  ) {
    let callback = onAction
    onAction = nil
    callback?("dismiss", nil)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
      self?.cleanup()
    }
  }

  private func share() {
    guard !selectionText.isEmpty, let root = Self.topViewController() else {
      cleanup()
      return
    }
    let controller = UIActivityViewController(activityItems: [selectionText], applicationActivities: nil)
    if let popover = controller.popoverPresentationController, let overlay = overlay {
      popover.sourceView = overlay
      popover.sourceRect = CGRect(x: overlay.bounds.midX, y: overlay.bounds.midY, width: 1, height: 1)
    }
    interaction?.dismissMenu()
    let callback = onAction
    onAction = nil
    root.present(controller, animated: true) {
      callback?("dismiss", nil)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
      self?.cleanup()
    }
  }

  private static func topViewController(_ base: UIViewController? = nil) -> UIViewController? {
    var root = base
    if root == nil {
      for scene in UIApplication.shared.connectedScenes {
        guard let windowScene = scene as? UIWindowScene else { continue }
        root = windowScene.keyWindow?.rootViewController
        if root != nil { break }
      }
    }
    if let navigation = root as? UINavigationController {
      return topViewController(navigation.visibleViewController)
    }
    if let tab = root as? UITabBarController {
      return topViewController(tab.selectedViewController)
    }
    if let presented = root?.presentedViewController {
      return topViewController(presented)
    }
    return root
  }

  private func fire(_ action: String, _ text: String?) {
    let callback = onAction
    onAction = nil
    interaction?.dismissMenu()
    callback?(action, text)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
      self?.cleanup()
    }
  }

  private func cleanup() {
    overlay?.removeFromSuperview()
    overlay = nil
    interaction = nil
    onAction = nil
    selectionText = ""
  }

  private func dismiss() {
    interaction?.dismissMenu()
    cleanup()
  }
}


final class SystemSettingsPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sshlink/system", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(SystemSettingsPlugin(), channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "openSettings" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let url = URL(string: UIApplication.openSettingsURLString) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { opened in
      result(opened)
    }
  }
}
