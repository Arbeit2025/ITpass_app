// ContentView.swift
// ITパスポート試験対策（iOSアプリ版）メイン画面
// 独学TODAY型の基本セット：一問一答ドリル、全問解説、チェック問題の復習。
// モードは 分野別演習／ランダム演習／模擬試験／チェック問題の復習／間違えた問題の復習。

import SwiftUI

// MARK: - 出題モード

enum QuizMode: Equatable {
    case category(QuestionCategory)
    case random
    case mock
    case checkedReview
    case wrongReview

    var title: String {
        switch self {
        case .category(let c): return "\(c.rawValue) 演習"
        case .random: return "ランダム演習"
        case .mock: return "模擬試験"
        case .checkedReview: return "チェック問題の復習"
        case .wrongReview: return "間違えた問題の復習"
        }
    }

    /// 模擬試験の目安時間（分）。本試験100問165分を20問に換算した約33分
    var guideMinutes: Int? {
        self == .mock ? 33 : nil
    }

    func makeQuestions(store: QuizStore) -> [Question] {
        switch self {
        case .category(let c):
            return itpassQuestions.filter { $0.category == c }.shuffled()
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
        }
    }
}

// MARK: - ホーム画面（モード選択＋成績）

struct ContentView: View {
    @StateObject private var store = QuizStore()
    @State private var showResetAlert = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    Text("ITパスポート試験対策のドリルアプリです。全\(itpassQuestions.count)問（ストラテジ系・マネジメント系・テクノロジ系の各20問）を一問一答形式で出題し、全問に解説が付きます。問題は全てオリジナルで、解いた記録とチェックした問題はこの端末に保存されます。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    statsCard
                    modeCard
                }
                .padding()
            }
            .navigationTitle("📘 ITパスポート対策")
            .navigationBarTitleDisplayMode(.inline)
        }
        .environmentObject(store)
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
                        .tint(s.attempts > 0 && Double(s.correct) / Double(s.attempts) < 0.6 ? .orange : .blue)
                }
            }

            Divider()

            HStack(spacing: 10) {
                statBox(value: "\(store.totalAttempts)", label: "解いた回数")
                statBox(value: "\(store.checkedQuestions.count)", label: "チェック中")
                statBox(value: "\(store.wrongQuestions.count)", label: "間違えた問題")
            }

            Text("正答率が6割未満の分野は弱点です。本試験の合格には、総合評価点600点以上（1000点満点）に加えて、分野別評価点が全て300点以上であることも必要です。")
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
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }

    private func statBox(value: String, label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.weight(.bold))
            Text(label).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 12))
    }

    // MARK: モード選択カード

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("✏️ 演習モード")
                .font(.headline)

            ForEach(QuestionCategory.allCases) { category in
                NavigationLink {
                    QuizView(mode: .category(category))
                } label: {
                    modeRow(title: "\(category.rawValue)（全20問）", systemImage: "doc.text.magnifyingglass")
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
                modeRow(title: "模擬試験（分野混合20問・目安33分）", systemImage: "timer")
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
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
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

struct QuizView: View {
    @EnvironmentObject private var store: QuizStore
    @Environment(\.dismiss) private var dismiss

    let mode: QuizMode

    @State private var questions: [Question] = []
    @State private var index = 0
    @State private var selected: Int? = nil
    @State private var correctCount = 0
    @State private var finished = false
    @State private var elapsedSeconds = 0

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
        .navigationTitle(mode.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if questions.isEmpty {
                questions = mode.makeQuestions(store: store)
            }
        }
        .onReceive(timer) { _ in
            if mode.guideMinutes != nil && !finished {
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
                        .background(Color.blue.opacity(0.15), in: Capsule())
                    Spacer()
                    Button {
                        store.toggleCheck(questionID: q.id)
                    } label: {
                        Label(store.isChecked(q.id) ? "チェック済み" : "チェック",
                              systemImage: store.isChecked(q.id) ? "bookmark.fill" : "bookmark")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .tint(.orange)
                }

                if let guide = mode.guideMinutes {
                    Text("経過時間 \(elapsedSeconds / 60)分\(elapsedSeconds % 60)秒（目安は約\(guide)分）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                ProgressView(value: Double(index), total: Double(questions.count))

                Text(q.text)
                    .font(.body.weight(.medium))
                    .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 10) {
                    ForEach(q.choices.indices, id: \.self) { i in
                        choiceButton(q: q, index: i)
                    }
                }

                if selected != nil {
                    explanationView(q)
                }
            }
            .padding()
        }
    }

    private func choiceButton(q: Question, index i: Int) -> some View {
        let answered = selected != nil
        let isAnswer = i == q.answerIndex
        let isSelected = selected == i
        return Button {
            guard selected == nil else { return }
            selected = i
            let correct = i == q.answerIndex
            if correct { correctCount += 1 }
            store.record(questionID: q.id, correct: correct)
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Text(["ア", "イ", "ウ", "エ"][i])
                    .font(.body.weight(.bold))
                Text(q.choices[i])
                    .font(.body)
                    .multilineTextAlignment(.leading)
                Spacer()
                if answered && isAnswer {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else if answered && isSelected {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.red)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(choiceBackground(answered: answered, isAnswer: isAnswer, isSelected: isSelected),
                        in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(answered)
    }

    private func choiceBackground(answered: Bool, isAnswer: Bool, isSelected: Bool) -> Color {
        guard answered else { return Color(.secondarySystemBackground) }
        if isAnswer { return Color.green.opacity(0.18) }
        if isSelected { return Color.red.opacity(0.15) }
        return Color(.secondarySystemBackground)
    }

    private func explanationView(_ q: Question) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(selected == q.answerIndex ? "⭕ 正解です" : "❌ 不正解（正解は「\(["ア", "イ", "ウ", "エ"][q.answerIndex])」）")
                .font(.headline)
                .foregroundStyle(selected == q.answerIndex ? .green : .red)

            VStack(alignment: .leading, spacing: 4) {
                Text("解説")
                    .font(.subheadline.weight(.bold))
                Text(q.explanation)
                    .font(.subheadline)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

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
            .controlSize(.large)
        }
    }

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
                Text("正答率 \(Int(rate * 100))％")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                Text(judgement(rate: rate))
                    .font(.headline)
                    .foregroundStyle(rate >= 0.6 ? .green : .orange)
                    .multilineTextAlignment(.center)

                if mode.guideMinutes != nil {
                    Text("かかった時間：\(elapsedSeconds / 60)分\(elapsedSeconds % 60)秒（目安は約\(mode.guideMinutes ?? 0)分）")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text("※本試験の合否は、総合評価点（600点／1000点＝おおむね6割）など実際の得点で決まります。ここでの表示は学習の目安であり、合否を保証するものではありません。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("モード選択に戻る") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            .padding()
        }
    }

    private func judgement(rate: Double) -> String {
        if rate >= 0.6 {
            return "合格ラインの目安（6割）を超えています"
        } else if rate >= 0.5 {
            return "あと少しで6割の目安に届きます"
        } else {
            return "まずは基礎用語を固め直しましょう"
        }
    }
}

#Preview {
    ContentView()
}
