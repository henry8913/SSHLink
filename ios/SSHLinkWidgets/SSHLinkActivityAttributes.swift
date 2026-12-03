import ActivityKit
import Foundation

/// Attributes shared between the SSHLink app (which starts and updates the
/// Live Activity) and the `SSHLinkWidgets` extension (which renders it).
///
/// The file is compiled into both targets, so keep it dependency free.
@available(iOS 16.2, *)
struct SSHLinkActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var title: String
    var detail: String
    var connectedAt: Date
    var sessionCount: Int
  }

  /// A single Live Activity is used for the workspace overview.
  var workspace: String = "SSHLink"
}
