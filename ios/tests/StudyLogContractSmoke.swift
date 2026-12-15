import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

@main
enum StudyLogContractSmoke {
    static func main() async throws {
        let response = Data(#"{"date":"2030-01-02","goal":{"questions":15,"revision":4},"today":{"answered":3,"correct":2}}"#.utf8)
        let syntheticToken = String(repeating: "a", count: 32)
        var verbs = [String]()
        let client = StudyLogClient { request in
            let url = request.url!
            precondition(url.scheme == "https" && url.host == "studylog1.onrender.com")
            precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer " + syntheticToken)
            precondition(request.value(forHTTPHeaderField: "Accept") == "application/json")
            verbs.append(request.httpMethod!)
            var status = 200
            switch request.httpMethod {
            case "GET":
                precondition(url.path == "/api/itpass/v1/state")
                precondition(request.httpBody == nil)
            case "PUT":
                precondition(url.path == "/api/itpass/v1/goal")
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Int]
                precondition(body == ["questions": 20, "revision": 3])
                status = 409
            case "POST":
                precondition(url.path == "/api/itpass/v1/attempts")
                let body = try JSONSerialization.jsonObject(with: request.httpBody!) as! [String: Any]
                precondition(Set(body.keys) == Set(["attempts"]))
                let first = (body["attempts"] as! [[String: Any]])[0]
                precondition(Set(first.keys) == Set(["id", "correct", "answered_at"]))
                precondition(first["id"] as? String == "abcdefab-1234-4f00-9000-1234567890ab")
                precondition(first["correct"] as? Bool == true)
                precondition(first["answered_at"] as? String == "1970-01-01T00:00:00Z")
            default: fatalError("Unsupported verb")
            }
            return (response, HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: nil)!)
        }
        let state = try await client.state(token: syntheticToken)
        precondition(state.date == "2030-01-02" && state.today.answered == 3 && state.today.correct == 2)
        let (latest, conflict) = try await client.updateGoal(20, revision: 3, token: syntheticToken)
        precondition(conflict && latest.goal.questions == 15 && latest.goal.revision == 4)
        let attempt = StudyLogAttempt(correct: true, date: Date(timeIntervalSince1970: 0),
                                      id: UUID(uuidString: "ABCDEFAB-1234-4F00-9000-1234567890AB")!)
        _ = try await client.upload([attempt], token: syntheticToken)
        do {
            _ = try await client.upload(Array(repeating: attempt, count: 101), token: syntheticToken)
            fatalError("Oversize upload should not issue a request")
        } catch StudyLogError.invalidResponse {}
        precondition(verbs == ["GET", "PUT", "POST"])
        let unauthenticated = StudyLogClient { request in
            (Data(), HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!)
        }
        do {
            _ = try await unauthenticated.state(token: syntheticToken)
            fatalError("Unauthorized request should fail")
        } catch StudyLogError.unauthorized {}
        print("Studylog contract smoke checks passed.")
    }
}
