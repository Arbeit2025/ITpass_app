import Foundation

@main
struct PilotCaptureSmoke {
    static func main() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let storage = PilotFileStorage(url: folder.appendingPathComponent("pilot.json"))
        let firstRead = try storage.read()
        precondition(firstRead == nil, "Opt-in off by default")
        var capture = PilotCapture()
        let session = UUID()
        let another = UUID()
        let question = "public_question_not_shared"

        precondition(!capture.openExplanation(questionID: question, session: session))
        precondition(capture.answer(questionID: question, session: session, correct: false))
        precondition(capture.explanationCount == 0, "Answering cannot auto-open")
        precondition(capture.openExplanation(questionID: question, session: session))
        precondition(!capture.openExplanation(questionID: question, session: session))
        precondition(!capture.openExplanation(questionID: question, session: another))

        try storage.save(capture)
        capture = try storage.read()!
        precondition(capture.answer(questionID: question, session: session, correct: true))
        precondition(capture.answer(questionID: question, session: another, correct: false))
        precondition(capture.answer(questionID: "other_public_id", session: another, correct: true))
        precondition(capture.answerCount == 4 && capture.correctCount == 2)
        precondition(capture.retryCount == 1 && capture.explanationCount == 1)
        precondition(capture.events[0].item == capture.events[3].item, "Alias survives restart and different sessions")
        precondition(capture.events[0].item != capture.events[4].item, "Different questions have separate aliases")
        precondition(capture.events[0].session == capture.events[2].session)
        precondition(capture.events[0].session != capture.events[3].session)
        precondition(Set(capture.events.map(\.id)).count == capture.events.count)

        let exported = try capture.exportData()
        let object = try JSONSerialization.jsonObject(with: exported) as! [String: Any]
        precondition(Set(object.keys) == ["format", "version", "events"])
        precondition(object["format"] as? String == "studylog-itpass-pilot")
        precondition(object["version"] as? Int == 1)
        let events = object["events"] as! [[String: Any]]
        precondition(events.compactMap { $0["kind"] as? String } ==
                     ["answer", "explanation_opened", "answer", "answer", "answer"])
        let common: Set<String> = ["id", "item", "session", "category", "kind"]
        for event in events {
            let answer = event["kind"] as? String == "answer"
            precondition(Set(event.keys) == (answer ? common.union(["correct"]) : common))
            precondition(event["category"] as? String == "technology")
            for key in ["id", "item", "session"] {
                let value = event[key] as! String
                precondition(UUID(uuidString: value) != nil && value == value.lowercased())
            }
        }
        precondition(CommandLine.arguments.count == 2, "Pass the shared synthetic fixture")
        let fixtureURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let fixtureData = try Data(contentsOf: fixtureURL)
        let fixed = try JSONSerialization.jsonObject(with: fixtureData) as! [String: Any]
        precondition(Set(fixed.keys) == Set(object.keys))
        precondition((fixed["format"] as? String) == (object["format"] as? String))
        precondition((fixed["version"] as? Int) == (object["version"] as? Int))
        let fixedEvents = fixed["events"] as! [[String: Any]]
        precondition(fixedEvents.count == events.count)
        for (left, right) in zip(events, fixedEvents) {
            precondition(Set(left.keys) == Set(right.keys))
            precondition((left["kind"] as? String) == (right["kind"] as? String))
            precondition((left["category"] as? String) == (right["category"] as? String))
            precondition((left["correct"] as? Bool) == (right["correct"] as? Bool))
        }
        for i in events.indices {
            for j in events.indices {
                for key in ["id", "item", "session"] {
                    let fixedValue = fixedEvents[i][key] as! String
                    precondition(UUID(uuidString: fixedValue) != nil)
                    precondition((events[i][key] as! String == events[j][key] as! String)
                                 == (fixedValue == fixedEvents[j][key] as! String))
                }
            }
        }
        let onDisk = try Data(contentsOf: storage.url)
        let diskText = String(decoding: onDisk, as: UTF8.self)
        precondition(!diskText.contains(question), "Raw question ID is not saved")
        let exportText = String(decoding: exported, as: UTF8.self)
        precondition(!exportText.contains(question) && !exportText.contains("salt") && !exportText.contains("aliases"))

        let firstID = capture.events.first?.id
        for _ in capture.events.count..<PilotCapture.limit {
            precondition(capture.answer(questionID: question, session: session, correct: true))
        }
        precondition(capture.full && capture.events.count == 500)
        precondition(!capture.answer(questionID: question, session: session, correct: false))
        precondition(!capture.openExplanation(questionID: question, session: session))
        precondition(capture.events.first?.id == firstID, "Cap must preserve prior event order")
        let originalAlias = capture.events[0].item
        try storage.remove()
        let afterClear = try storage.read()
        precondition(afterClear == nil)
        var newCapture = PilotCapture()
        precondition(newCapture.answer(questionID: question, session: UUID(), correct: true))
        precondition(newCapture.events[0].item != originalAlias)
        print("Opt-in pilot record, reload, retry, export schema, cap and wipe passed.")
    }
}
