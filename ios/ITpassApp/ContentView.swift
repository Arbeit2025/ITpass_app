// ContentView.swift
// ITパスポート試験対策（iOSアプリ版）メイン画面
// 基本セット：一問一答ドリル、全問解説、チェック問題の復習。
// モードは 分野別演習／ランダム演習／分野混合演習／チェック問題の復習／間違えた問題の復習。

import SwiftUI

// MARK: - 出題モード

enum QuizMode: Equatable {
    /// 分野別演習は20問ずつのセット制（各分野100問＝5セット、セットは問題番号順）
    case category(QuestionCategory, set: Int)
    case random
    case mock
    case checkedReview
    case wrongReview
#if ITPASS_INTERNAL_PILOT
    case pilotTechnology
#endif

    /// 1セット当たりの問題数
    static let categorySetSize = 20

    var title: String {
        switch self {
        case .category(let c, let set): return "\(c.rawValue) 演習 第\(set)セット"
        case .random: return "ランダム演習"
        case .mock: return "分野混合演習"
        case .checkedReview: return "チェック問題の復習"
        case .wrongReview: return "間違えた問題の復習"
#if ITPASS_INTERNAL_PILOT
        case .pilotTechnology: return "技術分野・試行演習"
#endif
        }
    }

    var showsElapsedTime: Bool { self == .mock }

    @MainActor
    func makeQuestions(store: QuizStore) -> [Question] {
        switch self {
        case .category(let c, let set):
            // 問題番号（IDの数字部分）順に並べ、セット番号の区間だけを取り出してからシャッフルする
            let sorted = itpassQuestions.filter { $0.category == c }
                .sorted { (Int($0.id.dropFirst()) ?? 0) < (Int($1.id.dropFirst()) ?? 0) }
            return Array(sorted.dropFirst((set - 1) * QuizMode.categorySetSize).prefix(QuizMode.categorySetSize)).shuffled()
        case .random:
            return Array(itpassQuestions.shuffled().prefix(10))
        case .mock:
            // 分野混合（ストラテジ7問／マネジメント7問／テクノロジ6問＝20問）
            var picked: [Question] = []
            picked += itpassQuestions.filter { $0.category == .strategy }.shuffled().prefix(7)
            picked += itpassQuestions.filter { $0.category == .management }.shuffled().prefix(7)
            picked += itpassQuestions.filter { $0.category == .technology }.shuffled().prefix(6)
            return picked.shuffled()
        case .checkedReview:
            return store.checkedQuestions.shuffled()
        case .wrongReview:
            return store.wrongQuestions.shuffled()
#if ITPASS_INTERNAL_PILOT
        case .pilotTechnology:
            return Array(itpassQuestions.filter { $0.category == .technology }.shuffled().prefix(10))
#endif
        }
    }
}

// MARK: - ホーム画面（モード選択＋成績）

@MainActor
struct ContentView: View {
    @Environment(\.colorScheme) private var colorScheme
    private var palette: ITpassPalette { ITpassPalette(scheme: colorScheme) }
    @StateObject private var store = QuizStore()
#if ITPASS_NATIVE_STUDY_LINK
    @StateObject private var nativeStudyLink = NativeStudyLink(role: .itpass)
#else
    @StateObject private var studyLog = StudyLogSync()
#endif
    @Environment(\.scenePhase) private var scenePhase
    @State private var showStudyLog = false
    @State private var showResetAlert = false
#if ITPASS_INTERNAL_PILOT
    @StateObject private var pilot = PilotCaptureStore()
#endif

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statsCard
                    modeCard
                }
                .padding()
            }
            .itpassScreenTheme()
            .navigationTitle("📘 ITパスポート対策")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showStudyLog = true } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("設定")
                }
            }
        }
        .environmentObject(store)
#if ITPASS_NATIVE_STUDY_LINK
        .environmentObject(nativeStudyLink)
#else
        .environmentObject(studyLog)
#endif
#if ITPASS_INTERNAL_PILOT
        .environmentObject(pilot)
#endif
        .sheet(isPresented: $showStudyLog) {
            StudyLogSettingsView()
#if ITPASS_NATIVE_STUDY_LINK
                .environmentObject(nativeStudyLink)
#else
                .environmentObject(studyLog)
#endif
                .environmentObject(store)
#if ITPASS_INTERNAL_PILOT
                .environmentObject(pilot)
#endif
        }
        .task(id: scenePhase) {
            if scenePhase == .active {
#if ITPASS_NATIVE_STUDY_LINK
                nativeStudyLink.refresh()
#else
                await studyLog.syncNow()
#endif
            }
        }
    }

    // MARK: 成績カード

    private var statsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("📊 成績（分野別の正答率）")
                .font(.headline)

            ForEach(QuestionCategory.allCases) { category in
                let s = store.stats(for: category)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(category.rawValue)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if s.attempts > 0 {
                            Text("\(s.correct)／\(s.attempts)問正解（\(Int(Double(s.correct) / Double(s.attempts) * 100))％）")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("未回答")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    ProgressView(value: Double(s.correct), total: Double(max(s.attempts, 1)))
                        .tint(palette.accent)
                }
            }

            Divider()

            HStack(spacing: 10) {
                statBox(value: "\(store.totalAttempts)", label: "解いた回数")
                statBox(value: "\(store.checkedQuestions.count)", label: "チェック中")
                statBox(value: "\(store.wrongQuestions.count)", label: "間違えた問題")
            }

            Text("分野ごとの正答率を比べて、復習したい分野を見つけましょう。")
                .font(.caption)
                .foregroundStyle(.secondary)

            Button("学習記録をリセット", role: .destructive) {
                showResetAlert = true
            }
            .font(.subheadline)
            .alert("リセットしますか？", isPresented: $showResetAlert) {
                Button("リセット", role: .destructive) { store.resetAll() }
                Button("キャンセル", role: .cancel) {}
            } message: {
                Text("正誤の記録とチェックが全て消えます。")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func statBox(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.weight(.bold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(palette.inset, in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: モード選択カード

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("✏️ 演習モード")
                .font(.headline)

            ForEach(QuestionCategory.allCases) { category in
                let count = itpassQuestions.filter { $0.category == category }.count
                let setCount = (count + QuizMode.categorySetSize - 1) / QuizMode.categorySetSize
                ForEach(1...setCount, id: \.self) { set in
                    NavigationLink {
                        QuizView(mode: .category(category, set: set))
                    } label: {
                        modeRow(title: "\(category.rawValue) 第\(set)セット（\(QuizMode.categorySetSize)問）", systemImage: "doc.text.magnifyingglass")
                    }
                }
            }

            NavigationLink {
                QuizView(mode: .random)
            } label: {
                modeRow(title: "ランダム演習（10問）", systemImage: "shuffle")
            }

            NavigationLink {
                QuizView(mode: .mock)
            } label: {
                modeRow(title: "分野混合演習（20問）", systemImage: "timer")
            }

            Divider()

            NavigationLink {
                QuizView(mode: .checkedReview)
            } label: {
                modeRow(title: "チェック問題の復習（\(store.checkedQuestions.count)問）", systemImage: "bookmark.fill")
            }

            NavigationLink {
                QuizView(mode: .wrongReview)
            } label: {
                modeRow(title: "間違えた問題の復習（\(store.wrongQuestions.count)問）", systemImage: "exclamationmark.circle")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(palette.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func modeRow(title: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .font(.body)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
        .contentShape(Rectangle())
    }
}

// MARK: - クイズ画面（一問一答）

@MainActor
struct QuizView: View {
    @Environment(\.colorScheme) private var colorScheme
    private var palette: ITpassPalette { ITpassPalette(scheme: colorScheme) }
    @EnvironmentObject private var store: QuizStore
#if ITPASS_NATIVE_STUDY_LINK
    @EnvironmentObject private var nativeStudyLink: NativeStudyLink
    @State private var nativeShareFailed = false
#else
    @EnvironmentObject private var studyLog: StudyLogSync
#endif
    @Environment(\.dismiss) private var dismiss

    let mode: QuizMode

    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var correctCount = 0
    @State private var finished = false
    @State private var elapsedSeconds = 0
#if ITPASS_INTERNAL_PILOT
    @EnvironmentObject private var pilot: PilotCaptureStore
    @State private var pilotSession = UUID()
    @State private var pilotExplained = false
    @State private var pilotFirstAnswer = true
#endif

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if questions.isEmpty {
                emptyView
            } else if finished {
                resultView
            } else {
                questionView(questions[index])
            }
        }
        .itpassScreenTheme()
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if questions.isEmpty {
                questions = mode.makeQuestions(store: store)
            }
        }
        .onReceive(timer) { _ in
            if mode.showsElapsedTime && !finished {
                elapsedSeconds += 1
            }
        }
    }

    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("対象の問題がありません。")
                .font(.headline)
            Text(mode == .checkedReview
                 ? "演習中に問題の「チェック」ボタンを押すと、ここでまとめて復習できます。"
                 : "間違えた問題がまだありません。演習を解くと、間違えた問題がここに集まります。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("戻る") { dismiss() }
                .buttonStyle(.bordered)
        }
        .padding()
    }

    // MARK: 問題表示

    private func questionView(_ q: Question) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("第\(index + 1)問 ／ \(questions.count)問")
                        .font(.subheadline.weight(.semibold))
                    Text(q.category.rawValue)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .foregroundStyle(palette.accent)
                        .background(palette.inset, in: Capsule())
                    Spacer()
#if ITPASS_INTERNAL_PILOT
                    if mode != .pilotTechnology { bookmarkButton(q) }
#else
                    bookmarkButton(q)
#endif
                }

#if ITPASS_INTERNAL_PILOT
                if mode == .pilotTechnology && !pilot.canStart {
                    Text("試行記録の保存は停止しました。これ以降は書き出しに入りません。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
#endif
                if mode.showsElapsedTime {
                    Text("経過時間 \(elapsedSeconds / 60)分\(elapsedSeconds % 60)秒")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(index), total: Double(questions.count))
#if ITPASS_NATIVE_STUDY_LINK
                if nativeShareFailed {
                    Text("一部の回答をStudylogと共有できませんでした。このアプリ内の学習記録は残っています。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
#endif

                Text(q.text)
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(palette.card, in: RoundedRectangle(cornerRadius: 12))

                VStack(spacing: 10) {
                    ForEach(q.choices.indices, id: \.self) { i in
                        choiceButton(q: q, index: i)
                    }
                }

                if selected != nil {
#if ITPASS_INTERNAL_PILOT
                    if mode == .pilotTechnology { pilotFeedback(q) } else { explanationView(q) }
#else
                    explanationView(q)
#endif
                }
            }
            .padding()
        }
    }

    private func bookmarkButton(_ q: Question) -> some View {
        Button {
            store.toggleCheck(questionID: q.id)
        } label: {
            Label(store.isChecked(q.id) ? "チェック済み" : "チェック",
                  systemImage: store.isChecked(q.id) ? "bookmark.fill" : "bookmark")
                .font(.caption)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(palette.bookmark)
    }

    private func choiceButton(q: Question, index i: Int) -> some View {
        let answered = selected != nil
        let isAnswer = i == q.answerIndex
        let isSelected = selected == i
#if ITPASS_INTERNAL_PILOT
        let displayAnswer = isAnswer && (mode != .pilotTechnology || pilotExplained || selected == q.answerIndex)
#else
        let displayAnswer = isAnswer
#endif
        return Button {
            guard selected == nil else { return }
            selected = i
            let correct = i == q.answerIndex
#if ITPASS_INTERNAL_PILOT
            if mode == .pilotTechnology {
                if pilotFirstAnswer && correct { correctCount += 1 }
                pilotFirstAnswer = false
                pilot.answer(q, session: pilotSession, correct: correct)
                return
            }
#endif
            if correct { correctCount += 1 }
            store.record(questionID: q.id, correct: correct)
#if ITPASS_NATIVE_STUDY_LINK
            nativeStudyLink.refresh()
            if nativeStudyLink.state == .connected {
                let domain: String
                switch q.category {
                case .strategy: domain = "strategy"
                case .management: domain = "management"
                case .technology: domain = "technology"
                }
                do {
                    try nativeStudyLink.recordAttempt(.init(id: UUID(), at: Date(), isCorrect: correct, domain: domain))
                } catch {
                    nativeShareFailed = true
                }
            }
#else
            studyLog.record(correct: correct)
#endif
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Text(["ア", "イ", "ウ", "エ"][i])
                    .font(.body.weight(.bold))
                Text(q.choices[i])
                    .font(.body)
                    .multilineTextAlignment(.leading)
                Spacer()
                if answered && displayAnswer {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(palette.correct)
                        .accessibilityLabel(isSelected ? "選んだ正解" : "正解")
                } else if answered && isSelected {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(palette.incorrect)
                        .accessibilityLabel("選んだ不正解")
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.primary)
            .background(choiceBackground(answered: answered, isAnswer: displayAnswer, isSelected: isSelected),
                        in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(answered)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func choiceBackground(answered: Bool, isAnswer: Bool, isSelected: Bool) -> Color {
        guard answered else { return palette.card }
        if isAnswer { return palette.correctFill }
        if isSelected { return palette.incorrectFill }
        return palette.card
    }

    private func explanationView(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selected == q.answerIndex ? "⭕ 正解です" : "❌ 不正解（正解は「\(["ア", "イ", "ウ", "エ"][q.answerIndex])」）")
                .font(.headline)
                .foregroundStyle(selected == q.answerIndex ? palette.correct : palette.incorrect)

            VStack(alignment: .leading, spacing: 4) {
                Text("解説")
                    .font(.subheadline.weight(.bold))
                Text(q.explanation)
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(palette.card, in: RoundedRectangle(cornerRadius: 12))

            Button {
                if index + 1 < questions.count {
                    index += 1
                    selected = nil
                } else {
                    finished = true
                }
            } label: {
                Text(index + 1 < questions.count ? "次の問題へ" : "結果を見る")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.action)
            .controlSize(.large)
        }
    }

#if ITPASS_INTERNAL_PILOT
    private func pilotFeedback(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if pilotExplained {
                Text("解説").font(.headline)
                Text(q.explanation).font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(palette.card, in: RoundedRectangle(cornerRadius: 12))
            } else {
                Text(selected == q.answerIndex ? "正解です" : "不正解です")
                    .font(.headline)
                    .foregroundStyle(selected == q.answerIndex ? palette.correct : palette.incorrect)
                Button("解説を開く") {
                    pilot.openExplanation(q, session: pilotSession)
                    pilotExplained = true
                }
                .buttonStyle(.bordered)
            }
            if selected != q.answerIndex {
                Button("同じ問題にもう一度答える") {
                    selected = nil
                    pilotExplained = false
                }
                .buttonStyle(.bordered)
            }
            Button(index + 1 < questions.count ? "次の問題へ" : "結果を見る") {
                if index + 1 < questions.count {
                    index += 1
                    selected = nil
                    pilotExplained = false
                    pilotFirstAnswer = true
                } else {
                    finished = true
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.action)
            Text("正答率の表示は各問題の最初の回答を集計します。").font(.footnote).foregroundStyle(.secondary)
        }
    }
#endif

    // MARK: 結果表示

    private var resultView: some View {
        let total = questions.count
        let rate = total > 0 ? Double(correctCount) / Double(total) : 0
        return ScrollView {
            VStack(spacing: 16) {
                Text("結果")
                    .font(.title2.weight(.bold))

                Text("\(correctCount) ／ \(total) 問正解")
                    .font(.title.weight(.bold))
                Text("この演習の正答率 \(Int(rate * 100))％")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                if mode.showsElapsedTime {
                    Text("かかった時間：\(elapsedSeconds / 60)分\(elapsedSeconds % 60)秒")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text("この正答率は、このアプリで解いた問題の結果です。本試験の評価点や合否は判定しません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("モード選択に戻る") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(palette.action)
                    .controlSize(.large)
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(palette.card, in: RoundedRectangle(cornerRadius: 16))
            .padding()
        }
    }

}

#Preview {
    ContentView()
}
