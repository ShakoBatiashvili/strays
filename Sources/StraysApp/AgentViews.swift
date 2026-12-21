import SwiftUI
import StraysCore

enum AgentStyle {
    static func tint(_ state: AgentState?) -> Color {
        switch state {
        case .working: .green
        case .shellTask: .blue
        case .idle, .unknown, nil: .secondary
        }
    }
}

/// The status dot of an AI session row: pulsing when working, hollow when idle, a terminal glyph for a shell task.
struct AgentMarker: View {
    let state: AgentState
    let stale: Bool

    private var tint: Color { stale && state != .working ? Theme.stale : AgentStyle.tint(state) }

    var body: some View {
        marker.help(help)
    }

    @ViewBuilder private var marker: some View {
        switch state {
        case .working: PulsingDot()
        case .idle: Circle().strokeBorder(tint, lineWidth: 1.5).frame(width: 7, height: 7)
        case .shellTask: glyph("terminal.fill")
        case .unknown: glyph("questionmark.circle")
        }
    }

    private func glyph(_ name: String) -> some View {
        Color.clear.frame(width: 7, height: 7)
            .overlay(Image(systemName: name).font(.system(size: 10, weight: .semibold)).foregroundStyle(tint))
    }

    private var help: String {
        switch state {
        case .working: "Working: the session is in the middle of a turn."
        case .idle: stale ? "Idle for a long time." : "Idle: waiting for your next prompt."
        case .shellTask: "A shell command the session started is still running."
        case .unknown: "This session can't say whether it is working."
        }
    }
}

private struct PulsingDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        Circle().fill(Color.green).frame(width: 7, height: 7)
            .overlay(
                Circle().stroke(Color.green, lineWidth: 1.5)
                    .scaleEffect(pulsing ? 2.4 : 1)
                    .opacity(pulsing ? 0 : 0.7)
            )
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.3).repeatForever(autoreverses: false)) { pulsing = true }
            }
    }
}

private struct Spinner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turning = false

    var body: some View {
        Circle().trim(from: 0, to: 0.75)
            .stroke(Color.green, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            .frame(width: 10, height: 10)
            .rotationEffect(.degrees(turning ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) { turning = true }
            }
    }
}

/// "Working 2", "Idle 7", "Can't tell 1": a sub-heading inside the AI sessions section.
struct AgentGroupHeader: View {
    let group: AgentGroup
    let count: Int
    var collapsed: Bool? = nil
    var toggle: (() -> Void)? = nil

    private var tint: Color { group == .working ? .green : .secondary }

    var body: some View {
        if let toggle {
            Button(action: toggle) { label }.buttonStyle(.plain)
                .accessibilityLabel("\(group.title), \(count). \(collapsed == true ? "Show" : "Hide")")
        } else {
            label.accessibilityAddTraits(.isHeader)
        }
    }

    private var label: some View {
        HStack(spacing: 6) {
            if let collapsed {
                Image(systemName: "chevron.right")
                    .font(.system(size: 8, weight: .bold))
                    .rotationEffect(.degrees(collapsed ? 0 : 90))
                    .animation(.easeOut(duration: 0.2), value: collapsed)
                    .frame(width: 8)
            } else {
                Color.clear.frame(width: 8, height: 1)
            }
            icon
            Text(group.title).font(.system(size: 11, weight: .semibold))
            Text(verbatim: "\(count)").font(.system(size: 11, weight: .semibold)).monospacedDigit().opacity(0.7)
            Spacer()
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 3)
        .contentShape(Rectangle())
    }

    @ViewBuilder private var icon: some View {
        switch group {
        case .working: Spinner()
        case .idle: Image(systemName: "moon.zzz.fill").font(.system(size: 10))
        case .cantTell: Image(systemName: "questionmark.circle.fill").font(.system(size: 10))
        }
    }
}

/// "2 working" in the panel header, next to the stale chip's colour language.
struct WorkingChip: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(Color.green).frame(width: 6, height: 6)
            Text("\(count) working")
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(Color.green)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(Capsule().fill(Color.green.opacity(0.14)))
        .accessibilityLabel("\(count) AI sessions working")
    }
}
