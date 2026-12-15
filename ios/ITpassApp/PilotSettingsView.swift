#if ITPASS_INTERNAL_PILOT
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class PilotCaptureStore: ObservableObject {
    @Published private(set) var capture: PilotCapture?
    @Published private(set) var storageProblem = false
    private let storage = PilotFileStorage(url: URL.applicationSupportDirectory
        .appending(path: "ITpassInternalPilot", directoryHint: .isDirectory)
        .appending(path: "capture.json", directoryHint: .notDirectory))

    init() {
        do { capture = try storage.read() }
        catch { storageProblem = true }
    }

    var canStart: Bool { capture?.full == false && !storageProblem }

    func optIn() {
        guard capture == nil, !storageProblem else { return }
        save(PilotCapture())
    }

    func answer(_ question: Question, session: UUID, correct: Bool) {
        guard question.category == .technology, !storageProblem, var next = capture,
              next.answer(questionID: question.id, session: session, correct: correct) else { return }
        save(next)
    }

    func openExplanation(_ question: Question, session: UUID) {
        guard question.category == .technology, !storageProblem, var next = capture,
              next.openExplanation(questionID: question.id, session: session) else { return }
        save(next)
    }

    private func save(_ next: PilotCapture) {
        do {
            try storage.save(next)
            capture = next
        } catch { storageProblem = true }
    }

    func clearAndOptOut() {
        do {
            try storage.remove()
            capture = nil
            storageProblem = false
        } catch { storageProblem = true }
    }
}

private struct PilotJSONDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

@MainActor
struct PilotSettingsView: View {
    @EnvironmentObject private var pilot: PilotCaptureStore
    @Environment(\.dismiss) private var dismiss
    @State private var consent = false
    @State private var confirmClear = false
    @State private var confirmExport = false
    @State private var showExporter = false
    @State private var exportProblem = false
    @State private var document: PilotJSONDocument?

    var body: some View {
        NavigationStack {
            Form {
                Section("内部テスト・技術分野のみ") {
                    Text("この設定から始めた試行演習だけが対象です。正誤、解説を開いた順番、同じ問題の再回答を端末内に保存します。普段の演習・学習履歴・Studylogの通常同期には反映しません。")
                    Text("書き出すJSONには、回答の正誤、操作の種類と順番、技術分野名、無作為な問題・演習・操作IDだけが入ります。問題文や問題番号、回答内容、時刻、アカウント、端末識別子は含めません。自動送信はなく、保存先とStudylogへの取り込みは自分で選びます。")
                }
                if let capture = pilot.capture {
                    Section("端末内の試行記録") {
                        LabeledContent("回答", value: "\(capture.answerCount)")
                        LabeledContent("正解", value: "\(capture.correctCount)")
                        LabeledContent("不正解", value: "\(capture.answerCount - capture.correctCount)")
                        LabeledContent("解説を開いた回数", value: "\(capture.explanationCount)")
                        LabeledContent("再回答", value: "\(capture.retryCount)")
                        LabeledContent("保存した操作", value: "\(capture.events.count) / \(PilotCapture.limit)")
                        if capture.full {
                            Text("上限に達しました。記録の保存を再開したいときは、必要なファイルを書き出してから端末内の試行記録を消去してください。")
                        }
                        NavigationLink("技術分野の試行演習を始める") {
                            QuizView(mode: .pilotTechnology)
                        }
                        .disabled(!pilot.canStart)
                        Button("Studylog取り込み用JSONを書き出す") { confirmExport = true }
                            .disabled(capture.events.isEmpty)
                    }
                } else if !pilot.storageProblem {
                    Section("任意で試す") {
                        Toggle("記録と手動書き出しの内容を確認しました", isOn: $consent)
                        Button("この端末で試行記録を有効にする") { pilot.optIn() }.disabled(!consent)
                    }
                }
                if pilot.storageProblem {
                    Section { Text("試行記録を安全に読み書きできないため、新しい記録を停止しました。") }
                }
                if pilot.capture != nil || pilot.storageProblem {
                    Section {
                        Button("端末の試行記録を消去して無効にする", role: .destructive) {
                            confirmClear = true
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .itpassScreenTheme()
            .navigationTitle("試行学習データ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .confirmationDialog("試行記録を書き出しますか？", isPresented: $confirmExport, titleVisibility: .visible) {
                Button("保存先を選ぶ") {
                    do {
                        if let data = try pilot.capture?.exportData() {
                            document = PilotJSONDocument(data: data)
                            showExporter = true
                        }
                    } catch { exportProblem = true }
                }
            } message: {
                Text("正誤などの操作履歴と無作為なIDをJSONに保存します。信頼できる保存先を選び、Studylogの内部テスト版に手動で読み込んでください。")
            }
            .confirmationDialog("試行記録を消去しますか？", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("消去して無効にする", role: .destructive) {
                    pilot.clearAndOptOut()
                    consent = false
                }
            } message: {
                Text("この端末の試行記録と無作為な問題の対応表を消去します。普段の学習履歴や書き出し済みのファイルは消えません。")
            }
            .fileExporter(isPresented: $showExporter, document: document, contentType: .json,
                          defaultFilename: "studylog-itpass-pilot") { result in
                document = nil
                if case .failure = result { exportProblem = true }
            }
            .alert("書き出せませんでした", isPresented: $exportProblem) {
                Button("閉じる", role: .cancel) {}
            }
        }
    }
}
#endif
