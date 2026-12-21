import Foundation

public enum AgentState: Sendable, Equatable {
    case working, shellTask, idle, unknown

    var group: AgentGroup {
        switch self {
        case .working: .working
        case .shellTask, .idle: .idle
        case .unknown: .cantTell
        }
    }
}

public enum AgentGroup: Sendable, Equatable, CaseIterable {
    case working, idle, cantTell

    public var title: String {
        switch self {
        case .working: "Working"
        case .idle: "Idle"
        case .cantTell: "Can't tell"
        }
    }
}

extension Stray {
    /// What an AI session is doing right now; nil for rows that are not AI sessions.
    public var agentState: AgentState? {
        guard kind == .agent else { return nil }
        switch agentSession?.status {
        case .busy: return .working
        case .shell: return .shellTask
        case .idle: return .idle
        case .unknown, nil: return .unknown
        }
    }
}

public struct AgentSummary: Equatable, Sendable {
    public private(set) var working = 0
    public private(set) var shellTask = 0
    public private(set) var idle = 0
    public private(set) var unknown = 0

    public init(_ strays: [Stray]) {
        for state in strays.compactMap(\.agentState) {
            switch state {
            case .working: working += 1
            case .shellTask: shellTask += 1
            case .idle: idle += 1
            case .unknown: unknown += 1
            }
        }
    }

    public var total: Int { working + shellTask + idle + unknown }

    /// "2 working · 7 idle · 1 shell task", leaving out what is zero.
    public var text: String {
        var parts: [String] = []
        if working > 0 { parts.append("\(working) working") }
        if idle > 0 { parts.append("\(idle) idle") }
        if shellTask > 0 { parts.append("\(shellTask) shell task\(shellTask == 1 ? "" : "s")") }
        if unknown > 0 { parts.append("\(unknown) state unknown") }
        return parts.joined(separator: " · ")
    }
}

public struct AgentGroupRows: Equatable, Sendable {
    public var group: AgentGroup
    public var rows: [Stray]
}

public enum AgentGrouping {
    /// Working first, then idle (shell tasks included), then the ones that can't say. Order inside a group is kept.
    public static func groups(_ agents: [Stray]) -> [AgentGroupRows] {
        AgentGroup.allCases.compactMap { group in
            let rows = agents.filter { $0.agentState?.group == group }
            return rows.isEmpty ? nil : AgentGroupRows(group: group, rows: rows)
        }
    }
}

public enum AgentLiveStatus {
    /// Puts freshly read status files onto the rows of the last full scan (titles and everything else stay).
    public static func apply(_ fresh: [Int32: AgentSessionInfo], to strays: [Stray]) -> [Stray] {
        strays.map { stray in
            guard let pid = stray.agentSession?.pid, let latest = fresh[pid] else { return stray }
            var copy = stray
            copy.agentSession?.status = latest.status
            copy.agentSession?.updatedAt = latest.updatedAt
            copy.agentSession?.statusSince = latest.statusSince
            return copy
        }
    }
}
