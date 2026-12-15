import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct StudyLogState: Decodable {
    struct Goal: Decodable { let questions: Int; let revision: Int }
    struct Today: Decodable { let answered: Int; let correct: Int }
    let date: String
    let goal: Goal
    let today: Today
}

struct StudyLogAttempt: Codable, Identifiable {
    let id: String
    let correct: Bool
    let answered_at: String

    init(correct: Bool, date: Date = Date(), id: UUID = UUID()) {
        self.id = id.uuidString.lowercased()
        self.correct = correct
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)!
        self.answered_at = formatter.string(from: date)
    }
}

enum StudyLogError: Error, Equatable {
    case credential, invalidResponse, unauthorized
}

// Do not forward Authorization headers to redirected URLs.
private final class StudyLogNoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest,
                    completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

struct StudyLogClient {
    private struct Attempts: Encodable { let attempts: [StudyLogAttempt] }
    private struct Goal: Encodable { let questions: Int; let revision: Int }
    private let send: (URLRequest) async throws -> (Data, URLResponse)

    init(send: @escaping (URLRequest) async throws -> (Data, URLResponse) = { request in
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.urlCache = nil
        config.timeoutIntervalForRequest = 12
        config.timeoutIntervalForResource = 16
        let session = URLSession(configuration: config, delegate: StudyLogNoRedirect(), delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        return try await session.data(for: request)
    }) { self.send = send }

    private func request(_ path: String, method: String, token: String, body: Data? = nil,
                         allowsConflict: Bool = false) async throws -> (StudyLogState, Bool) {
        guard let url = URL(string: "https://studylog1.onrender.com/api/itpass/v1/" + path) else {
            throw StudyLogError.invalidResponse
        }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if body != nil { request.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let (data, response) = try await send(request)
        guard let http = response as? HTTPURLResponse else { throw StudyLogError.invalidResponse }
        let conflict = http.statusCode == 409 && allowsConflict
        if http.statusCode == 401 || http.statusCode == 403 { throw StudyLogError.unauthorized }
        guard http.statusCode == 200 || conflict else { throw StudyLogError.invalidResponse }
        return (try JSONDecoder().decode(StudyLogState.self, from: data), conflict)
    }

    func state(token: String) async throws -> StudyLogState {
        try await request("state", method: "GET", token: token).0
    }

    func updateGoal(_ questions: Int, revision: Int, token: String) async throws -> (StudyLogState, Bool) {
        let data = try JSONEncoder().encode(Goal(questions: questions, revision: revision))
        return try await request("goal", method: "PUT", token: token, body: data, allowsConflict: true)
    }

    func upload(_ attempts: [StudyLogAttempt], token: String) async throws -> StudyLogState {
        guard !attempts.isEmpty, attempts.count <= 100 else { throw StudyLogError.invalidResponse }
        let data = try JSONEncoder().encode(Attempts(attempts: attempts))
        return try await request("attempts", method: "POST", token: token, body: data).0
    }
}

