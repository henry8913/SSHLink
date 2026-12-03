import ActivityKit
import SwiftUI
import WidgetKit

// MARK: - Shared style

enum SSHLinkWidgetStyle {
  static let ink = Color(red: 0.05, green: 0.06, blue: 0.08)
  static let panel = Color(red: 0.10, green: 0.12, blue: 0.15)
  static let accent = Color(red: 0.44, green: 0.93, blue: 0.72)
  static let accentSoft = Color(red: 0.44, green: 0.93, blue: 0.72).opacity(0.16)
  static let muted = Color.white.opacity(0.60)
  static let hairline = Color.white.opacity(0.10)

  static let background = LinearGradient(
    colors: [Color(red: 0.09, green: 0.11, blue: 0.14), ink],
    startPoint: .topLeading,
    endPoint: .bottomTrailing
  )
}

// MARK: - Widget bundle

@main
struct SSHLinkWidgetsBundle: WidgetBundle {
  @WidgetBundleBuilder
  var body: some Widget {
    SSHLinkWidget()
    SSHLinkLiveActivity()
  }
}

// MARK: - Static home screen widget

struct SSHLinkEntry: TimelineEntry {
  let date: Date
}

struct SSHLinkProvider: TimelineProvider {
  func placeholder(in context: Context) -> SSHLinkEntry {
    SSHLinkEntry(date: Date())
  }

  func getSnapshot(in context: Context, completion: @escaping (SSHLinkEntry) -> Void) {
    completion(SSHLinkEntry(date: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<SSHLinkEntry>) -> Void) {
    // Purely static widget: one entry is enough until the next reload.
    completion(Timeline(entries: [SSHLinkEntry(date: Date())], policy: .never))
  }
}

struct SSHLinkWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SSHLinkWidget", provider: SSHLinkProvider()) { entry in
      SSHLinkWidgetView(entry: entry)
    }
    .configurationDisplayName("SSHLink")
    .description("Your private SSH workspace, one tap away.")
    .supportedFamilies([.systemSmall, .systemMedium])
  }
}

struct SSHLinkWidgetView: View {
  @Environment(\.widgetFamily) private var family
  let entry: SSHLinkEntry

  var body: some View {
    Group {
      if family == .systemMedium {
        mediumContent
      } else {
        smallContent
      }
    }
    .sshlinkWidgetPadding()
    .modifier(SSHLinkWidgetBackground(background: SSHLinkWidgetStyle.background))
    .widgetURL(URL(string: "sshlink://demo"))
  }

  private var smallContent: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .top) {
        SSHLinkShieldMark()
        Spacer(minLength: 4)
        Text("PRO")
          .font(.system(size: 8, weight: .heavy, design: .rounded))
          .tracking(1.2)
          .foregroundColor(SSHLinkWidgetStyle.accent)
          .padding(.horizontal, 6)
          .padding(.vertical, 3)
          .background(
            Capsule().fill(SSHLinkWidgetStyle.accentSoft)
          )
      }
      Spacer(minLength: 8)
      Text("SSHLink")
        .font(.system(size: 17, weight: .bold, design: .rounded))
        .foregroundColor(.white)
        .minimumScaleFactor(0.8)
      Text("Private SSH workspace")
        .font(.system(size: 10, weight: .medium))
        .foregroundColor(SSHLinkWidgetStyle.muted)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.top, 2)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }

  private var mediumContent: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(spacing: 12) {
        SSHLinkShieldMark(size: 42)
        VStack(alignment: .leading, spacing: 3) {
          HStack(spacing: 6) {
            Text("SSHLink")
              .font(.system(size: 18, weight: .bold, design: .rounded))
              .foregroundColor(.white)
            Text("PRO")
              .font(.system(size: 8, weight: .heavy, design: .rounded))
              .tracking(1.2)
              .foregroundColor(SSHLinkWidgetStyle.accent)
              .padding(.horizontal, 6)
              .padding(.vertical, 2)
              .background(Capsule().fill(SSHLinkWidgetStyle.accentSoft))
          }
          Text("Private SSH workspace")
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(SSHLinkWidgetStyle.muted)
            .lineLimit(1)
        }
        Spacer(minLength: 8)
        Image(systemName: "arrow.up.right")
          .font(.system(size: 12, weight: .bold))
          .foregroundColor(SSHLinkWidgetStyle.accent)
          .frame(width: 28, height: 28)
          .background(Circle().fill(Color.white.opacity(0.06)))
      }
      Spacer(minLength: 10)
      Rectangle()
        .fill(SSHLinkWidgetStyle.hairline)
        .frame(height: 1)
      HStack(spacing: 6) {
        Image(systemName: "lock.fill")
          .font(.system(size: 9, weight: .semibold))
        Text("Encrypted connections · On-device keys")
          .font(.system(size: 9.5, weight: .medium))
          .lineLimit(1)
      }
      .foregroundColor(SSHLinkWidgetStyle.muted)
      .padding(.top, 8)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
  }
}

struct SSHLinkShieldMark: View {
  var size: CGFloat = 34

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
        .fill(SSHLinkWidgetStyle.accentSoft)
      RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
        .stroke(SSHLinkWidgetStyle.accent.opacity(0.35), lineWidth: 1)
      Image(systemName: "lock.shield.fill")
        .font(.system(size: size * 0.46, weight: .semibold))
        .foregroundColor(SSHLinkWidgetStyle.accent)
    }
    .frame(width: size, height: size)
  }
}

// MARK: - Widget background helpers

private struct SSHLinkWidgetBackground<Background: View>: ViewModifier {
  let background: Background

  @ViewBuilder
  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) { background }
    } else {
      content.background(background)
    }
  }
}

private struct SSHLinkWidgetPadding: ViewModifier {
  @ViewBuilder
  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      // WidgetKit applies its own content margins on iOS 17+.
      content
    } else {
      content.padding(14)
    }
  }
}

private extension View {
  func sshlinkWidgetPadding() -> some View {
    modifier(SSHLinkWidgetPadding())
  }
}

// MARK: - Live Activity

struct SSHLinkLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: SSHLinkActivityAttributes.self) { context in
      SSHLinkLockScreenView(state: context.state)
        .activityBackgroundTint(SSHLinkWidgetStyle.ink)
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 8) {
            Image(systemName: "lock.shield.fill")
              .font(.system(size: 18, weight: .semibold))
              .foregroundColor(SSHLinkWidgetStyle.accent)
            Text("SSHLink")
              .font(.system(size: 14, weight: .bold, design: .rounded))
              .foregroundColor(.white)
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          Text(sessionLabel(context.state.sessionCount))
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(SSHLinkWidgetStyle.accent)
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 4) {
            Text(context.state.title)
              .font(.system(size: 14, weight: .semibold))
              .foregroundColor(.white)
              .lineLimit(1)
            HStack(spacing: 6) {
              Text(context.state.detail.isEmpty ? "Live session" : context.state.detail)
                .lineLimit(1)
              Text("·")
              Text(context.state.connectedAt, style: .timer)
                .monospacedDigit()
            }
            .font(.system(size: 11.5, weight: .medium))
            .foregroundColor(SSHLinkWidgetStyle.muted)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      } compactLeading: {
        Image(systemName: "lock.shield.fill")
          .foregroundColor(SSHLinkWidgetStyle.accent)
      } compactTrailing: {
        Text("\(max(context.state.sessionCount, 1))")
          .font(.system(size: 12, weight: .bold, design: .rounded))
          .monospacedDigit()
          .foregroundColor(SSHLinkWidgetStyle.accent)
      } minimal: {
        Image(systemName: "terminal.fill")
          .foregroundColor(SSHLinkWidgetStyle.accent)
      }
      .widgetURL(URL(string: "sshlink://demo"))
      .keylineTint(SSHLinkWidgetStyle.accent)
    }
  }

  private func sessionLabel(_ count: Int) -> String {
    let value = max(count, 1)
    return value == 1 ? "1 session" : "\(value) sessions"
  }
}

struct SSHLinkLockScreenView: View {
  let state: SSHLinkActivityAttributes.ContentState

  var body: some View {
    HStack(spacing: 12) {
      ZStack {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .fill(SSHLinkWidgetStyle.accentSoft)
        Image(systemName: "lock.shield.fill")
          .font(.system(size: 19, weight: .semibold))
          .foregroundColor(SSHLinkWidgetStyle.accent)
      }
      .frame(width: 42, height: 42)

      VStack(alignment: .leading, spacing: 3) {
        Text(state.title)
          .font(.system(size: 15, weight: .bold, design: .rounded))
          .foregroundColor(.white)
          .lineLimit(1)
        Text(state.detail.isEmpty ? "Private SSH workspace" : state.detail)
          .font(.system(size: 11.5, weight: .medium))
          .foregroundColor(SSHLinkWidgetStyle.muted)
          .lineLimit(1)
      }

      Spacer(minLength: 8)

      VStack(alignment: .trailing, spacing: 3) {
        Text(state.connectedAt, style: .timer)
          .font(.system(size: 15, weight: .semibold, design: .rounded))
          .monospacedDigit()
          .foregroundColor(SSHLinkWidgetStyle.accent)
        Text(sessionLabel)
          .font(.system(size: 10, weight: .medium))
          .foregroundColor(SSHLinkWidgetStyle.muted)
      }
    }
    .padding(.horizontal, 16)
    .padding(.vertical, 12)
  }

  private var sessionLabel: String {
    let value = max(state.sessionCount, 1)
    return value == 1 ? "1 session" : "\(value) sessions"
  }
}
