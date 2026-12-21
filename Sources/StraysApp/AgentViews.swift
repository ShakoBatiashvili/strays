import SwiftUI
import QuartzCore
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
    var body: some View { LoopingShape(kind: .pulse).frame(width: 7, height: 7) }
}

private struct Spinner: View {
    var body: some View { LoopingShape(kind: .spinner).frame(width: 10, height: 10) }
}

private enum LoopKind { case pulse, spinner }

/// The pulsing dot and the spinner, animated by Core Animation. SwiftUI's own `repeatForever` re-renders the whole
/// panel every frame (about 55% of a core), and keeps doing it while the popover is closed. Core Animation runs
/// these in the render server instead, so they cost the app nothing and stop by themselves when nothing is on screen.
private struct LoopingShape: NSViewRepresentable {
    let kind: LoopKind

    func makeNSView(context: Context) -> LoopingShapeView { LoopingShapeView(kind: kind) }
    func updateNSView(_ view: LoopingShapeView, context: Context) {}
}

private final class LoopingShapeView: NSView {
    private static let animationKey = "loop"
    private let kind: LoopKind
    private let dot = CAShapeLayer()
    private let ring = CAShapeLayer()

    init(kind: LoopKind) {
        self.kind = kind
        super.init(frame: .zero)
        wantsLayer = true
        ring.fillColor = nil
        ring.lineCap = .round
        switch kind {
        case .pulse:
            ring.lineWidth = 1.5
            ring.opacity = 0.7  // the resting look, which is also what Reduce Motion shows
            layer?.addSublayer(dot)
        case .spinner:
            ring.lineWidth = 1.8
            ring.strokeEnd = 0.75
        }
        layer?.addSublayer(ring)
        applyColors()
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func isAccessibilityElement() -> Bool { false }

    override func layout() {
        super.layout()
        let side = min(bounds.width, bounds.height)
        let size = CGSize(width: side, height: side)
        let center = CGPoint(x: bounds.midX, y: bounds.midY)
        for shape in [dot, ring] {
            shape.bounds = CGRect(origin: .zero, size: size)
            shape.position = center
            shape.path = CGPath(ellipseIn: shape.bounds, transform: nil)
        }
        startAnimation()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        startAnimation()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColors()
    }

    private func applyColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            let green = NSColor.systemGreen.cgColor
            ring.strokeColor = green
            dot.fillColor = green
        }
    }

    private func startAnimation() {
        guard window != nil, ring.animation(forKey: Self.animationKey) == nil,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        ring.add(animation(), forKey: Self.animationKey)
    }

    private func animation() -> CAAnimation {
        switch kind {
        case .pulse:
            let grow = CABasicAnimation(keyPath: "transform.scale")
            grow.fromValue = 1
            grow.toValue = 2.4
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = 0.7
            fade.toValue = 0
            let group = CAAnimationGroup()
            group.animations = [grow, fade]
            group.duration = 1.3
            group.timingFunction = CAMediaTimingFunction(name: .easeOut)
            group.repeatCount = .infinity
            return group
        case .spinner:
            let turn = CABasicAnimation(keyPath: "transform.rotation.z")
            turn.fromValue = 0
            turn.toValue = -2 * Double.pi  // a layer's positive angle is anticlockwise; the panel turns clockwise
            turn.duration = 0.9
            turn.timingFunction = CAMediaTimingFunction(name: .linear)
            turn.repeatCount = .infinity
            return turn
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
