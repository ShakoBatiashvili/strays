import Foundation
import Testing
@testable import StraysCore

struct AgentActivityTests {
    let now = Fixtures.now

    @Test func stateFollowsTheSessionStatus() {
        #expect(Fixtures.agent(1, .busy).agentState == .working)
        #expect(Fixtures.agent(2, .shell).agentState == .shellTask)
        #expect(Fixtures.agent(3, .idle).agentState == .idle)
        #expect(Fixtures.agent(4, .unknown).agentState == .unknown)
        #expect(Fixtures.agent(5, nil).agentState == .unknown)
        #expect(Fixtures.strays().first { $0.kind == .server }?.agentState == nil)
    }

    @Test func summaryCountsEachStateAndSaysItInWords() {
        let rows = [Fixtures.agent(1, .busy), Fixtures.agent(2, .busy), Fixtures.agent(3, .idle), Fixtures.agent(4, .shell), Fixtures.agent(5, nil)]
        let summary = AgentSummary(rows)
        #expect(summary.working == 2 && summary.idle == 1 && summary.shellTask == 1 && summary.unknown == 1)
        #expect(summary.total == 5)
        #expect(summary.text == "2 working · 1 idle · 1 shell task · 1 state unknown")
        #expect(AgentSummary([Fixtures.agent(1, .shell), Fixtures.agent(2, .shell)]).text == "2 shell tasks")
        #expect(AgentSummary([]).text.isEmpty)
    }

    @Test func summaryIgnoresRowsThatAreNotAISessions() {
        #expect(AgentSummary(Fixtures.strays()).total == 2)
    }

    @Test func groupsPutWorkingFirstKeepOrderAndDropEmptyOnes() {
        let rows = [Fixtures.agent(1, .idle), Fixtures.agent(2, .busy), Fixtures.agent(3, .shell),
                    Fixtures.agent(4, nil), Fixtures.agent(5, .busy), Fixtures.agent(6, .idle)]
        let groups = AgentGrouping.groups(rows)
        #expect(groups.map(\.group) == [.working, .idle, .cantTell])
        #expect(groups[0].rows.map(\.root.pid) == [2, 5])
        #expect(groups[1].rows.map(\.root.pid) == [1, 3, 6])
        #expect(groups[2].rows.map(\.root.pid) == [4])
        #expect(AgentGrouping.groups([Fixtures.agent(1, .idle)]).map(\.group) == [.idle])
        #expect(AgentGrouping.groups([]).isEmpty)
    }

    @Test func labelsSayWhatTheSessionIsDoing() {
        #expect(Formatting.agentState(Fixtures.agent(1, .busy, since: 180), now: now) == "Working 3m")
        #expect(Formatting.agentState(Fixtures.agent(2, .idle, since: 420), now: now) == "Idle 7m")
        #expect(Formatting.agentState(Fixtures.agent(3, .shell, since: 900), now: now) == "Shell task running")
        #expect(Formatting.agentState(Fixtures.agent(4, nil), now: now) == "State unknown")
        #expect(Formatting.agentState(Fixtures.strays().first { $0.kind == .server }!, now: now) == nil)
    }

    @Test func aWorkingLabelWithoutATimeIsJustWorking() {
        var row = Fixtures.agent(1, .busy)
        row.agentSession?.statusSince = nil
        #expect(Formatting.agentState(row, now: now) == "Working")
    }

    @Test func freshStatusesReplaceOnlyTheStatusFieldsOfKnownRows() {
        let rows = [Fixtures.agent(1, .idle, since: 3600), Fixtures.agent(2, .busy, since: 60), Fixtures.strays().first { $0.kind == .server }!]
        let fresh = AgentSessionInfo(pid: 1, sessionID: "s-1", status: .busy, updatedAt: now, statusSince: now, title: "ignored")
        let updated = AgentLiveStatus.apply([1: fresh], to: rows)
        #expect(updated[0].agentState == .working)
        #expect(updated[0].agentSession?.statusSince == now)
        #expect(updated[0].agentSession?.title == "Session 1")
        #expect(updated[1] == rows[1])
        #expect(updated[2] == rows[2])
    }
}
