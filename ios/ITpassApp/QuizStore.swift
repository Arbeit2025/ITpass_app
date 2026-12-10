// QuizStore.swift
// ITパスポート試験対策：学習記録の状態管理と端末への保存（UserDefaults）
// 問題ごとの正誤履歴、チェック（ブックマーク）した問題、分野別の成績を端末に保存する。

import Combine
import Foundation

@MainActor
final class QuizStore: ObservableObject {
    /// 問題ID → 回答した回数
    @Published private(set) var attempts: [String: Int] = [:]
    /// 問題ID → 正解した回数
    @Published private(set) var corrects: [String: Int] = [:]
    /// 問題ID → 直近の回答結果（true = 正解）。「間違えた問題の復習」の対象判定に使う
    @Published private(set) var lastResults: [String: Bool] = [:]
    /// チェック（ブックマーク）した問題ID
    @Published private(set) var checkedIDs: Set<String> = []

    private let key = "itpass-app-ios-v1"

    init() {
        load()
    }

    // MARK: - 記録

    func record(questionID: String, correct: Bool) {
        attempts[questionID, default: 0] += 1
        if correct {
            corrects[questionID, default: 0] += 1
        }
        lastResults[questionID] = correct
        save()
    }

    func toggleCheck(questionID: String) {
        if checkedIDs.contains(questionID) {
            checkedIDs.remove(questionID)
        } else {
            checkedIDs.insert(questionID)
        }
        save()
    }

    func isChecked(_ questionID: String) -> Bool {
        checkedIDs.contains(questionID)
    }

    func resetAll() {
        attempts = [:]
        corrects = [:]
        lastResults = [:]
        checkedIDs = []
        save()
    }

    // MARK: - 復習対象

    /// 直近で間違えた問題（復習モード用）
    var wrongQuestions: [Question] {
        itpassQuestions.filter { lastResults[$0.id] == false }
    }

    /// チェックした問題（チェック復習モード用）
    var checkedQuestions: [Question] {
        itpassQuestions.filter { checkedIDs.contains($0.id) }
    }

    // MARK: - 成績

    /// 分野ごとの（回答数, 正解数）
    func stats(for category: QuestionCategory) -> (attempts: Int, correct: Int) {
        var a = 0
        var c = 0
        for q in itpassQuestions where q.category == category {
            a += attempts[q.id, default: 0]
            c += corrects[q.id, default: 0]
        }
        return (a, c)
    }

    var totalAttempts: Int { attempts.values.reduce(0, +) }
    var totalCorrect: Int { corrects.values.reduce(0, +) }

    /// 分野ごとの正答率（0.0〜1.0）。未回答なら nil
    func accuracy(for category: QuestionCategory) -> Double? {
        let s = stats(for: category)
        guard s.attempts > 0 else { return nil }
        return Double(s.correct) / Double(s.attempts)
    }

    // MARK: - 保存

    private struct Saved: Codable {
        var attempts: [String: Int]
        var corrects: [String: Int]
        var lastResults: [String: Bool]
        var checkedIDs: [String]
    }

    private func save() {
        let saved = Saved(
            attempts: attempts,
            corrects: corrects,
            lastResults: lastResults,
            checkedIDs: Array(checkedIDs)
        )
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        let validIDs = Set(itpassQuestions.map { $0.id })
        attempts = saved.attempts.filter { validIDs.contains($0.key) }
        corrects = saved.corrects.filter { validIDs.contains($0.key) }
        lastResults = saved.lastResults.filter { validIDs.contains($0.key) }
        checkedIDs = Set(saved.checkedIDs).intersection(validIDs)
    }
}
