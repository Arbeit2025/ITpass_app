#if ITPASS_INTERNAL_PILOT
import CryptoKit
import Foundation

struct PilotEvent: Codable {
    enum Kind: String, Codable { case answer, explanationOpened = "explanation_opened" }
    let id: String
    let item: String
    let session: String
    let category: String
    let kind: Kind
    let correct: Bool?
}

struct PilotExport: Encodable {
    let format = "studylog-itpass-pilot"
    let version = 1
    let events: [PilotEvent]
}

struct PilotCapture: Codable {
    static let limit = 500
    private var salt = Data((UUID().uuidString + UUID().uuidString).utf8)
    private var aliases: [String: String] = [:]
    private(set) var events: [PilotEvent] = []

    var full: Bool { events.count >= Self.limit }
    var answerCount: Int { events.filter { $0.kind == .answer }.count }
    var correctCount: Int { events.filter { $0.kind == .answer && $0.correct == true }.count }
    var explanationCount: Int { events.filter { $0.kind == .explanationOpened }.count }

    var retryCount: Int {
        var latest: [String: Bool] = [:]
        var retries = 0
        for event in events where event.kind == .answer {
            let key = event.session + "/" + event.item
            if latest[key] == false { retries += 1 }
            latest[key] = event.correct
        }
        return retries
    }

    private func localKey(for questionID: String) -> String {
        HMAC<SHA256>.authenticationCode(for: Data(questionID.utf8), using: SymmetricKey(data: salt))
            .map { String(format: "%02x", $0) }.joined()
    }

    @discardableResult
    mutating func answer(questionID: String, session: UUID, correct: Bool) -> Bool {
        guard !full else { return false }
        let key = localKey(for: questionID)
        let alias = aliases[key] ?? UUID().uuidString.lowercased()
        aliases[key] = alias
        events.append(event(item: alias, session: session, kind: .answer, correct: correct))
        return true
    }

    @discardableResult
    mutating func openExplanation(questionID: String, session: UUID) -> Bool {
        guard !full, let alias = aliases[localKey(for: questionID)] else { return false }
        let sessionID = session.uuidString.lowercased()
        guard events.last(where: { $0.item == alias && $0.session == sessionID })?.kind == .answer else {
            return false
        }
        events.append(event(item: alias, session: session, kind: .explanationOpened, correct: nil))
        return true
    }

    private func event(item: String, session: UUID, kind: PilotEvent.Kind, correct: Bool?) -> PilotEvent {
        PilotEvent(id: UUID().uuidString.lowercased(), item: item, session: session.uuidString.lowercased(),
                   category: "technology", kind: kind, correct: correct)
    }

    func exportData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(PilotExport(events: events))
    }
}

struct PilotFileStorage {
    let url: URL

    func read() throws -> PilotCapture? {
        do {
            let data = try Data(contentsOf: url)
            let capture = try JSONDecoder().decode(PilotCapture.self, from: data)
            guard capture.events.count <= PilotCapture.limit else { throw CocoaError(.fileReadCorruptFile) }
            return capture
        } catch let err as CocoaError where err.code == .fileReadNoSuchFile || err.code == .fileNoSuchFile {
            return nil
        }
    }

    func save(_ capture: PilotCapture) throws {
        var folder = url.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        #if os(iOS)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try folder.setResourceValues(attributes)
        try JSONEncoder().encode(capture).write(to: url, options: [.atomic, .completeFileProtection])
        #else
        try JSONEncoder().encode(capture).write(to: url, options: .atomic)
        #endif
    }

    func remove() throws {
        do { try FileManager.default.removeItem(at: url) }
        catch let err as CocoaError where err.code == .fileNoSuchFile || err.code == .fileReadNoSuchFile {}
    }
}
#endif
