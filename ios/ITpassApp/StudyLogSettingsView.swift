import SwiftUI

#if ITPASS_NATIVE_STUDY_LINK
@MainActor
struct StudyLogSettingsView: View {
    @EnvironmentObject private var link: NativeStudyLink
    @Environment(\.dismiss) private var dismiss
    @State private var showConsent = false
    @State private var showDisconnect = false
    @State private var showGoal = false
    @State private var goalText = ""
    @State private var errorMessage = ""
#if ITPASS_INTERNAL_PILOT
    @State private var showPilot = false
#endif

    private var validGoal: Int? {
        guard let value = Int(goalText), (1...200).contains(value) else { return nil }
        return value
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("連携と共有データ") {
                    Text("連携は任意で、共有するデータは連携先ごとに異なります。同じiPhoneのStudylogと連携するには、両方のアプリで許可してください。Web・トークン・インターネット通信は使いません。")
                    Text("連携後の通常演習から、正誤、回答時刻、重複を防ぐランダムなID、分野をStudylogと共有します。1日の目標問題数は両方のアプリから確認・変更できます。問題文・問題ID・選択肢・メモ・過去の回答は共有しません。")
                }
                Section("同じiPhoneのStudylog") {
                    HStack(spacing: 12) {
                        Image("SyncStudylogIcon").resizable().scaledToFit()
                            .frame(width: 42, height: 42).clipShape(RoundedRectangle(cornerRadius: 10))
                            .accessibilityHidden(true)
                        Text("Studylog")
                        Spacer()
                        if link.state == .disabled {
                            Button { showConsent = true } label: {
                                Image(systemName: "plus.circle.fill").font(.title2)
                            }
                            .accessibilityLabel("Studylogを追加")
                        }
                    }
                    switch link.state {
                    case .unavailable:
                        Text("このビルドでは端末内の連携領域を利用できません。")
                    case .disabled:
                        Text("＋を押して、このiPhoneのStudylogを追加できます。")
                    case .waiting:
                        Text("Studylog側の許可を待っています。同じiPhoneのStudylogを開き、設定からITパスポートとの連携を許可してください。まだ回答は共有しません。")
                        Button("連携の許可を取り消す", role: .destructive) { showDisconnect = true }
                    case .connected:
                        Label("連携中", systemImage: "checkmark.circle")
                        if let goal = link.dailyGoal {
                            LabeledContent("共通の1日目標", value: "\(goal) 問")
                        }
                        Button("目標を設定") {
                            goalText = link.dailyGoal.map { String($0) } ?? ""
                            showGoal = true
                        }
                        Button("連携を解除", role: .destructive) { showDisconnect = true }
                    }
                    Button("連携状況を更新") { link.refresh() }
                }
#if ITPASS_INTERNAL_PILOT
                Section("内部テスト") {
                    Button("試行学習データ") { showPilot = true }
                    Text("試行演習の記録は自動共有しません。手動でJSONに書き出す場合だけ、正誤、操作の種類と順番、分野、ランダムなIDがファイルに入ります。")
                }
#endif
                if !errorMessage.isEmpty {
                    Section("連携メッセージ") { Text(errorMessage) }
                }
            }
            .scrollContentBackground(.hidden)
            .itpassScreenTheme()
            .navigationTitle("設定と連携")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("閉じる") { dismiss() } } }
            .confirmationDialog("Studylogとの連携を許可しますか？", isPresented: $showConsent, titleVisibility: .visible) {
                Button("この端末で許可する") { change { try link.setEnabled(true) } }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("両方で許可した後、演習の正誤、回答時刻、ランダムなID、分野と共通の目標問題数をこの端末内で共有します。")
            }
            .confirmationDialog("Studylogとの連携の許可を取り消しますか？", isPresented: $showDisconnect, titleVisibility: .visible) {
                Button("許可を取り消す", role: .destructive) { change { try link.setEnabled(false) } }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("これ以降の共有を止めます。このアプリ内の学習履歴は残ります。")
            }
            .alert("共通の1日目標", isPresented: $showGoal) {
                TextField("問題数（1〜200）", text: $goalText).keyboardType(.numberPad)
                Button("保存") {
                    if let validGoal { change { try link.setGoal(validGoal) } }
                }
                .disabled(validGoal == nil)
                Button("キャンセル", role: .cancel) {}
            }
#if ITPASS_INTERNAL_PILOT
            .sheet(isPresented: $showPilot) { PilotSettingsView() }
#endif
            .onAppear { link.refresh() }
        }
    }

    private func change(_ action: () throws -> Void) {
        do {
            link.refresh()
            try action()
            errorMessage = ""
        } catch {
            errorMessage = "連携設定を保存できませんでした。連携状況を更新して、もう一度お試しください。"
        }
    }
}
#else

@MainActor
struct StudyLogSettingsView: View {
    @EnvironmentObject private var sync: StudyLogSync
    @Environment(\.dismiss) private var dismiss
#if ITPASS_INTERNAL_PILOT
    @State private var showPilot = false
#endif
    @State private var token = ""
    @State private var consent = false
    @State private var showDisconnect = false
    @State private var editGoal = false
    @State private var goalText = ""
    @State private var goalRevision = 0

    var body: some View {
        NavigationStack {
            Form {
                Section("連携先と共有するデータ") {
                    Text("連携は任意です。Studylog Webとの同期を有効にすると、接続後の各回答の正誤・回答時刻・重複防止用のランダムIDを送信します。当日の回答数・正解数と共通の1日目標を確認でき、目標を変更すると同期先にも反映されます。")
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
#if ITPASS_INTERNAL_PILOT
                Section("内部テスト") {
                    Button("試行学習データ") { showPilot = true }
                    Text("試行演習の記録は自動送信しません。手動でJSONに書き出す場合だけ、正誤、操作の種類と順番、分野、ランダムなIDがファイルに入ります。")
                }
#endif
                if sync.busy { ProgressView() }
                if !sync.status.isEmpty {
                    Section("連携メッセージ") { Text(sync.status) }
                }
            }
            .scrollContentBackground(.hidden)
            .itpassScreenTheme()
            .navigationTitle("設定と連携")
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
#if ITPASS_INTERNAL_PILOT
            .sheet(isPresented: $showPilot) { PilotSettingsView() }
#endif
            .task { await sync.syncNow() }
        }
    }
}
#endif
