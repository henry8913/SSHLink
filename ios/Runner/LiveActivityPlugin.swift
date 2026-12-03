import ActivityKit
import Flutter
import UIKit

/// Bridges Live Activities to Flutter over the `sshlink/live_activity` channel.
///
/// All ActivityKit calls are guarded by iOS 16.2 availability, so the app keeps
/// running on iOS 15 where the feature is simply unavailable.
@available(iOS 16.2, *)
final class LiveActivityPlugin: NSObject, FlutterPlugin {
  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sshlink/live_activity", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(LiveActivityPlugin(channel: channel), channel: channel)
  }

  private let channel: FlutterMethodChannel

  private init(channel: FlutterMethodChannel) {
    self.channel = channel
    super.init()
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = (call.arguments as? [String: Any]) ?? [:]
    switch call.method {
    case "isSupported":
      result(ActivityAuthorizationInfo().areActivitiesEnabled)
    case "start":
      start(state: contentState(from: args), result: result)
    case "update":
      update(state: contentState(from: args), result: result)
    case "end":
      end(state: contentState(from: args), activityId: args["id"] as? String, result: result)
    case "endAll":
      endAll(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - Actions

  private func start(state: SSHLinkActivityAttributes.ContentState, result: @escaping FlutterResult) {
    guard ActivityAuthorizationInfo().areActivitiesEnabled else {
      result(false)
      return
    }

    // Keep a single workspace activity: re-running a shortcut refreshes it
    // instead of stacking duplicates on the lock screen.
    if let existing = Activity<SSHLinkActivityAttributes>.activities.first {
      Task { @MainActor in
        await existing.update(ActivityContent(state: state, staleDate: nil))
        result(true)
      }
      return
    }

    do {
      _ = try Activity<SSHLinkActivityAttributes>.request(
        attributes: SSHLinkActivityAttributes(),
        content: ActivityContent(state: state, staleDate: nil),
        pushType: nil
      )
      result(true)
    } catch {
      result(
        FlutterError(
          code: "live_activity_unavailable",
          message: error.localizedDescription,
          details: nil
        )
      )
    }
  }

  private func update(state: SSHLinkActivityAttributes.ContentState, result: @escaping FlutterResult) {
    let activities = Activity<SSHLinkActivityAttributes>.activities
    guard !activities.isEmpty else {
      result(false)
      return
    }
    Task { @MainActor in
      for activity in activities {
        await activity.update(ActivityContent(state: state, staleDate: nil))
      }
      result(true)
    }
  }

  private func end(
    state: SSHLinkActivityAttributes.ContentState,
    activityId: String?,
    result: @escaping FlutterResult
  ) {
    var activities = Activity<SSHLinkActivityAttributes>.activities
    if let activityId, !activityId.isEmpty {
      activities = activities.filter { $0.id == activityId }
    }
    guard !activities.isEmpty else {
      result(false)
      return
    }
    let content = ActivityContent(state: state, staleDate: nil)
    Task { @MainActor in
      for activity in activities {
        await activity.end(content, dismissalPolicy: .immediate)
      }
      result(true)
    }
  }

  private func endAll(result: @escaping FlutterResult) {
    let activities = Activity<SSHLinkActivityAttributes>.activities
    guard !activities.isEmpty else {
      result(false)
      return
    }
    Task { @MainActor in
      for activity in activities {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
      result(true)
    }
  }

  // MARK: - Arguments

  private func contentState(from args: [String: Any]) -> SSHLinkActivityAttributes.ContentState {
    let title = (args["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
    let detail = (args["detail"] as? String) ?? ""
    let sessionCount = (args["sessionCount"] as? NSNumber)?.intValue ?? 0

    let connectedAt: Date
    if let milliseconds = (args["connectedAt"] as? NSNumber)?.doubleValue, milliseconds > 0 {
      connectedAt = Date(timeIntervalSince1970: milliseconds / 1000.0)
    } else {
      connectedAt = Date()
    }

    return SSHLinkActivityAttributes.ContentState(
      title: (title?.isEmpty == false ? title! : "SSHLink"),
      detail: detail,
      connectedAt: connectedAt,
      sessionCount: max(sessionCount, 0)
    )
  }
}
