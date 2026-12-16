import Foundation

@main
@MainActor
struct NativeStudyLinkSmoke {
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let study = NativeStudyLink(role: .studylog, testDirectory: folder)
        let drill = NativeStudyLink(role: .itpass, testDirectory: folder)
        let entry = NativeStudyLink.Attempt(id: UUID(), at: Date(), isCorrect: true, domain: "technology")
        precondition(study.state == .disabled)
        try study.setEnabled(true)
        precondition(study.state == .waiting)
        try drill.recordAttempt(entry)
        try drill.setEnabled(true)
        study.refresh()
        precondition(study.state == .connected && study.attempts.isEmpty)
        try drill.recordAttempt(entry)
        try drill.recordAttempt(entry)
        try drill.setGoal(7)
        study.refresh()
        precondition(study.attempts == [entry] && study.dailyGoal == 7)
        try study.setGoal(9)
        let reopened = NativeStudyLink(role: .itpass, testDirectory: folder)
        precondition(reopened.state == .connected && reopened.dailyGoal == 9)
        try study.setEnabled(false)
        drill.refresh()
        precondition(study.state == .disabled && drill.state == .waiting)
        precondition(study.dailyGoal == nil && study.attempts.isEmpty)
        try study.setEnabled(true)
        precondition(study.state == .connected && study.attempts.isEmpty && study.dailyGoal == nil)
        try drill.recordAttempt(.init(id: UUID(), at: Date(), isCorrect: false, domain: "strategy"))
        study.refresh()
        precondition(study.attempts.count == 1 && study.attempts.first?.isCorrect == false)
        print("Native link: consent, deduplication, bidirectional goal, restart, revoke and relink passed")
    }
}
