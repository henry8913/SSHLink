import AppIntents
import Foundation
import UIKit

/// Siri / Shortcuts entry points for SSHLink.
///
/// Both intents launch the app and hand it a `sshlink://` deep link that the
/// Flutter side routes through `lib/platform/deep_links.dart`.
@available(iOS 16.0, *)
struct OpenSSHLinkDemoIntent: AppIntent {
  static var title: LocalizedStringResource = "Open SSHLink demo"
  static var description = IntentDescription("Opens the SSHLink sandbox demo terminal.")
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    try await SSHLinkDeepLink.open("sshlink://demo")
    return .result()
  }
}

@available(iOS 16.0, *)
struct OpenSSHLinkHostsIntent: AppIntent {
  static var title: LocalizedStringResource = "Open SSHLink hosts"
  static var description = IntentDescription("Opens your SSHLink host list.")
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    try await SSHLinkDeepLink.open("sshlink://hosts")
    return .result()
  }
}

@available(iOS 16.0, *)
enum SSHLinkDeepLink {
  enum LinkError: Error {
    case invalidURL
  }

  /// Opens the URL through UIKit so it flows through `SceneDelegate` exactly
  /// like a widget tap or a link from another app.
  @MainActor
  static func open(_ string: String) async throws {
    guard let url = URL(string: string) else { throw LinkError.invalidURL }
    _ = await UIApplication.shared.open(url)
  }
}

@available(iOS 16.0, *)
struct SSHLinkAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: OpenSSHLinkDemoIntent(),
      phrases: [
        "Open the demo in \(.applicationName)",
        "Start a demo session in \(.applicationName)",
      ],
      shortTitle: "Demo terminal",
      systemImageName: "terminal"
    )
    AppShortcut(
      intent: OpenSSHLinkHostsIntent(),
      phrases: [
        "Open my hosts in \(.applicationName)",
        "Show my servers in \(.applicationName)",
      ],
      shortTitle: "Host list",
      systemImageName: "server.rack"
    )
  }
}
