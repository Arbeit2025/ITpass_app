import Foundation
import Combine

/// V1 local-only link. Each app atomically writes its own file; no network or bearer credentials.
@MainActor
final class NativeStudyLink: ObservableObject {
    static let group = "group.com.arbeit.studylog.link"
    enum Role: String, Codable {
        case studylog, itpass
        var peer: Self { self == .studylog ? .itpass : .studylog }
    }
    enum State: Equatable { case unavailable, disabled, waiting, connected }
    enum LinkError: Error { case unavailable, notConnected, invalidInput }
    struct Attempt: Codable, Hashable, Identifiable {
        let id: UUID
        let at: Date
        let isCorrect: Bool
        let domain: String
        var valid: Bool { ["strategy", "management", "technology"].contains(domain) && at.timeIntervalSinceReferenceDate.isFinite }
    }
    private struct Goal: Codable {
        let value: Int
        let revision: Int
    }
    private struct Record: Codable {
        var consent: UUID?
        var peer: UUID?
        var goal: Goal?
        var attempts: [Attempt] = []
    }
    @Published private(set) var state: State = .unavailable
    @Published private(set) var dailyGoal: Int?
    @Published private(set) var attempts: [Attempt] = []
    private let role: Role
    private let directory: URL?

    init(role: Role) {
        self.role = role
        directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.group)?
            .appendingPathComponent("NativeStudyLink-v1", isDirectory: true)
        refresh()
    }

    // Filesystem-based contract tests can use an isolated directory with no real learner data.
    init(role: Role, testDirectory: URL) {
        self.role = role
        directory = testDirectory
        refresh()
    }

    func refresh() {
        do {
            let (mine, theirs) = try readPair()
            guard mine.consent != nil else { return update(.disabled) }
            guard theirs.consent != nil else { return update(.waiting) }
            let (localGoal, peerGoal) = goals(mine, theirs)
            let selected = winner(localGoal, peerGoal)
            let linkedAttempts = role == .studylog && theirs.peer == mine.consent ? theirs.attempts : []
            update(.connected, goal: selected?.value, attempts: linkedAttempts)
        } catch {
            update(.unavailable)
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        let mine = try read(role)
        if !enabled || mine.consent == nil {
            let record = Record(consent: enabled ? UUID() : nil)
            try write(record)
        }
        refresh()
    }

    func setGoal(_ value: Int) throws {
        guard (1...200).contains(value) else { throw LinkError.invalidInput }
        let (mine, theirs) = try readPair()
        var current = try bound(mine, to: theirs)
        let (localGoal, peerGoal) = goals(mine, theirs)
        let revision = max(localGoal?.revision ?? 0, peerGoal?.revision ?? 0)
        guard revision < Int.max else { throw LinkError.invalidInput }
        current.goal = Goal(value: value, revision: revision + 1)
        try write(current)
        refresh()
    }

    func recordAttempt(_ attempt: Attempt) throws {
        guard role == .itpass, attempt.valid else { throw LinkError.invalidInput }
        let (mine, theirs) = try readPair()
        guard mine.consent != nil, theirs.consent != nil else {
            refresh()
            return
        }
        var current = try bound(mine, to: theirs)
        guard !current.attempts.contains(where: { $0.id == attempt.id }) else { return }
        let since = attempt.at.addingTimeInterval(-30 * 24 * 60 * 60)
        current.attempts = Array((current.attempts.filter { $0.at >= since } + [attempt]).suffix(5_000))
        try write(current)
        refresh()
    }

    private func goals(_ mine: Record, _ theirs: Record) -> (Goal?, Goal?) {
        (mine.peer == theirs.consent ? mine.goal : nil, theirs.peer == mine.consent ? theirs.goal : nil)
    }

    private func winner(_ local: Goal?, _ peer: Goal?) -> Goal? {
        guard let local else { return peer }
        guard let peer else { return local }
        if local.revision == peer.revision { return role == .studylog ? local : peer }
        return local.revision > peer.revision ? local : peer
    }

    private func bound(_ mine: Record, to theirs: Record) throws -> Record {
        guard let consent = mine.consent, let peer = theirs.consent else { throw LinkError.notConnected }
        return mine.peer == peer ? mine : Record(consent: consent, peer: peer)
    }

    private func update(_ state: State, goal: Int? = nil, attempts: [Attempt] = []) {
        if self.state != state { self.state = state }
        if dailyGoal != goal { dailyGoal = goal }
        if self.attempts != attempts { self.attempts = attempts }
    }

    private func readPair() throws -> (Record, Record) { (try read(role), try read(role.peer)) }

    private func read(_ role: Role) throws -> Record {
        guard let directory else { throw LinkError.unavailable }
        let url = directory.appendingPathComponent(role.rawValue + ".json")
        do {
            let data = try Data(contentsOf: url)
            guard data.count <= 1_000_000 else { throw LinkError.invalidInput }
            return try JSONDecoder().decode(Record.self, from: data)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return Record()
        }
    }

    private func write(_ record: Record) throws {
        guard var directory else { throw LinkError.unavailable }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        let url = directory.appendingPathComponent(role.rawValue + ".json")
        #if os(iOS)
        let options: Data.WritingOptions = [.atomic, .completeFileProtection]
#else
        let options: Data.WritingOptions = [.atomic]
#endif
        try JSONEncoder().encode(record).write(to: url, options: options)
    }
}
