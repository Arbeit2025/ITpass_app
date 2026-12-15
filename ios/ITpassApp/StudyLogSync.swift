import Combine
import Foundation
import Security

private enum StudyLogKeychain {
    private static func query(_ suffix: String?) -> [String: Any] { [

        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "com.arbeit.itpass.studylog" + (suffix.map { ".staging." + $0 } ?? ""),
        kSecAttrAccount as String: "itpass-sync-token"
    ] }

    static func read(_ suffix: String?) throws -> String? {
        var request = query(suffix)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data,
              let token = String(data: data, encoding: .utf8) else { throw StudyLogError.credential }
        return token
    }

    static func add(_ token: String, suffix: String?) throws {
        var request = query(suffix)
        request[kSecValueData as String] = Data(token.utf8)
        request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        guard SecItemAdd(request as CFDictionary, nil) == errSecSuccess else { throw StudyLogError.credential }
    }

    static func remove(_ suffix: String?) throws {
        let status = SecItemDelete(query(suffix) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw StudyLogError.credential }
    }
}

@MainActor
final class StudyLogSync: ObservableObject {
    @Published private(set) var linked = false
    @Published private(set) var busy = false
    @Published private(set) var state: StudyLogState?
    @Published private(set) var pendingCount = 0
    @Published private(set) var status = ""

    private let client = StudyLogClient()
    private var token: String?
    private var queue: [StudyLogAttempt] = []
    private var queueReady = false
    private var startingUp = true
    var webURL: URL? { client.origin }
    var isStaging: Bool { StudyLogClient.isStaging }

    private var outbox: URL {
        let directory = client.storageSuffix.map { "StudyLogSync-Staging-" + $0 } ?? "StudyLogSync"
        return URL.applicationSupportDirectory
            .appending(path: directory, directoryHint: .isDirectory)
            .appending(path: "outbox.json", directoryHint: .notDirectory)
    }

    init() {
        guard client.origin != nil else {
            status = "テスト用の接続先が設定されていないか無効です。同期は無効です。"
            return
        }
        do {
            token = try StudyLogKeychain.read(client.storageSuffix)
            linked = token != nil
            if token == nil {
                // A previous disconnect may have ended before removing the file.
                try discardOutbox()
            }
            try loadOutboxIfNeeded()
            startingUp = false
        } catch {
            // Do not send or replace an unreadable queue or assume a locked keychain is empty.
            status = "連携の保存データを読み込めませんでした。ロックを解除してアプリを開き直してください。"
        }
    }

    func connect(rawToken: String) async {
        guard !startingUp, !linked, !busy, queueReady else { return }
        let candidate = rawToken.trimmingCharacters(in: .whitespacesAndNewlines)
        // The token is opaque, but only printable non-space ASCII is legal in this header.
        guard (32...512).contains(candidate.utf8.count),
              candidate.utf8.allSatisfy({ (33...126).contains($0) }) else {
            status = "Studylog Webで発行したITパスポート専用トークンを確認してください。"
            return
        }
        busy = true
        defer { busy = false }
        do {
            let remote = try await client.state(token: candidate)
            try StudyLogKeychain.add(candidate, suffix: client.storageSuffix)
            token = candidate
            linked = true
            state = remote
            status = "Studylogと連携しました。"
        } catch { setNetworkError(error) }
    }

    func disconnect() {
        guard !busy, client.origin != nil else { return }
        do {
            try StudyLogKeychain.remove(client.storageSuffix)
        } catch {
            status = "トークンを消去できませんでした。端末のロックを解除して再試行してください。"
            return
        }
        token = nil
        linked = false
        state = nil
        queue = []
        pendingCount = 0
        do {
            try discardOutbox()
            queueReady = true
            startingUp = false
            status = "連携を解除しました。アプリ内の学習履歴は残っています。"
        } catch {
            queueReady = false
            status = "トークンは消去しましたが、未送信データを消去できませんでした。解除を再試行してください。"
        }
    }

    func record(correct: Bool) {
        guard linked, queueReady, token != nil else { return }
        let next = queue + [StudyLogAttempt(correct: correct)]
        do {
            try saveOutbox(next)
            loadInMemory(next)
        } catch {
            status = "この回答を同期用に保存できませんでした。アプリ内の学習履歴は残っています。"
            return
        }
        Task { await syncNow() }
    }

    func syncNow() async {
        guard !startingUp, !busy, queueReady, let token else { return }
        busy = true
        defer { busy = false }
        do {
            state = try await client.state(token: token)
            try await flush(token: token)
            status = "同期しました。"
        } catch { setNetworkError(error) }
    }

    func updateGoal(_ questions: Int, revision: Int) async {
        guard (1...200).contains(questions), revision >= 0,
              !startingUp, !busy, queueReady, let token else { return }
        busy = true
        defer { busy = false }
        do {
            let (latest, conflict) = try await client.updateGoal(questions, revision: revision, token: token)
            state = latest
            if conflict {
                status = "Studylog Webで目標が更新されました。最新の目標を確認して、必要なら入力し直してください。"
            }
            do {
                try await flush(token: token)
                if !conflict { status = "共通の学習目標を保存しました。" }
            } catch {
                if !conflict { status = "目標は保存しました。まだ送信できていない回答は端末に残っています。" }
            }
        } catch { setNetworkError(error) }
    }

    private func flush(token: String) async throws {
        while !queue.isEmpty {
            let batch = Array(queue.prefix(100))
            let latest = try await client.upload(batch, token: token)
            let ids = Set(batch.map(\.id))
            // A foreground practice answer may have been queued while the request was in flight.
            let remaining = queue.filter { !ids.contains($0.id) }
            try saveOutbox(remaining)
            loadInMemory(remaining)
            state = latest
        }
    }

    private func loadInMemory(_ attempts: [StudyLogAttempt]) {
        queue = attempts
        pendingCount = attempts.count
    }

    private func loadOutboxIfNeeded() throws {
        do {
            let data = try Data(contentsOf: outbox)
            loadInMemory(try JSONDecoder().decode([StudyLogAttempt].self, from: data))
        } catch let err as CocoaError where err.code == .fileReadNoSuchFile || err.code == .fileNoSuchFile {
            loadInMemory([])
        }
        queueReady = true
    }

    private func saveOutbox(_ attempts: [StudyLogAttempt]) throws {
        if attempts.isEmpty {
            try discardOutbox()
            return
        }
        var directory = outbox.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var attributes = URLResourceValues()
        attributes.isExcludedFromBackup = true
        try directory.setResourceValues(attributes)
        try JSONEncoder().encode(attempts).write(to: outbox, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    private func discardOutbox() throws {
        do { try FileManager.default.removeItem(at: outbox) }
        catch let err as CocoaError where err.code == .fileNoSuchFile || err.code == .fileReadNoSuchFile {}
    }

    private func setNetworkError(_ error: Error) {
        if (error as? StudyLogError) == .unauthorized {
            status = "Studylogに接続できません。トークンが無効な場合は連携を解除して、Studylog Webで再発行してください。"
        } else {
            status = "同期できませんでした。通信を確認してもう一度お試しください。未送信の回答は端末に残ります。"
        }
    }
}
