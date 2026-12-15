import SwiftUI

@MainActor
struct StudyLogSettingsView: View {
    @EnvironmentObject private var sync: StudyLogSync
    @Environment(\.dismiss) private var dismiss
    @State private var token = ""
    @State private var consent = false
    @State private var showDisconnect = false
    @State private var editGoal = false
    @State private var goalText = ""
    @State private var goalRevision = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("送信されるデータ") {
                    Text("連携は任意です。接続後の各回答から、正誤・回答時刻・重複を防ぐためのランダムIDだけをStudylogへ送ります。両方のアプリで当日の回答数と正解数、および共通の1日目標を確認できます。")
                    Text("問題文・問題ID・選択肢・メモは送信しません。接続前の回答はさかのぼって送りません。")
                }
                if sync.linked {
                    Section("Studylogの状況") {
                        if let state = sync.state {
                            LabeledContent("学習日（日本時間）", value: state.date)
                            LabeledContent("当日の回答", value: "\(state.today.answered) 問")
                            LabeledContent("当日の正解", value: "\(state.today.correct) 問")
                            LabeledContent("共通の1日目標", value: "\(state.goal.questions) 問")
                            Button("目標を変更") {
                                goalText = String(state.goal.questions)
                                goalRevision = state.goal.revision
                                editGoal = true
                            }
                            .disabled(sync.busy)
                        }
                        LabeledContent("未送信の回答", value: "\(sync.pendingCount) 問")
                        Button("今すぐ同期") { Task { await sync.syncNow() } }
                            .disabled(sync.busy)
                    }
                    Section {
                        Button("連携を解除", role: .destructive) { showDisconnect = true }
                            .disabled(sync.busy)
                    }
                } else {
                    Section("連携を開始") {
                        if let url = sync.webURL {
                            Link(sync.isStaging ? "テスト用Studylog Webを開く" : "Studylog Webを開く", destination: url)
                        }
                        Text("Studylog WebでITパスポート専用トークンを発行して貼り付けてください。")
                        SecureField("ITパスポート専用トークン", text: $token)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Toggle("送信されるデータを確認しました", isOn: $consent)
                        Button("Studylogと連携") {
                            let value = token
                            token = ""
                            Task { await sync.connect(rawToken: value) }
                        }
                        .disabled(sync.webURL == nil || !consent || token.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sync.busy)
                        Button("端末に残った連携データを消去", role: .destructive) { showDisconnect = true }
                            .disabled(sync.busy || sync.webURL == nil)
                    }
                }
                if sync.busy { ProgressView() }
                if !sync.status.isEmpty {
                    Section("連携メッセージ") { Text(sync.status) }
                }
            }
            .scrollContentBackground(.hidden)
            .itpassScreenTheme()
            .navigationTitle("Studylog連携")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } }
            }
            .alert("共通の1日目標", isPresented: $editGoal) {
                TextField("問題数（1〜200）", text: $goalText)
                    .keyboardType(.numberPad)
                Button("保存") {
                    guard let value = Int(goalText), (1...200).contains(value) else { return }
                    let revision = goalRevision
                    Task { await sync.updateGoal(value, revision: revision) }
                }
                .disabled(Int(goalText).map { !(1...200).contains($0) } ?? true)
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("この目標はStudylog Webにも反映されます。")
            }
            .confirmationDialog("Studylog連携を解除しますか？", isPresented: $showDisconnect, titleVisibility: .visible) {
                Button("解除する", role: .destructive) {
                    sync.disconnect()
                    token = ""
                    consent = false
                }
            } message: {
                Text("この端末のトークンと未送信の回答を消去します。アプリ内の学習履歴と送信済みのStudylogデータは消えません。トークン自体を失効させるにはStudylog Webを使ってください。")
            }
            .task { await sync.syncNow() }
        }
    }
}
