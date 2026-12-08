// Question.swift
// ITパスポート試験対策：問題1件分のデータ構造と分野の定義
// 問題は全てこのアプリのために作成したオリジナル問題であり、IPAの過去問題ではない。

import Foundation

/// ITパスポート試験の3分野
enum QuestionCategory: String, CaseIterable, Identifiable {
    case strategy = "ストラテジ系"
    case management = "マネジメント系"
    case technology = "テクノロジ系"

    var id: String { rawValue }
}

struct Question: Identifiable, Equatable {
    /// 例："S01"（ストラテジ）／"M01"（マネジメント）／"T01"（テクノロジ）
    let id: String
    let category: QuestionCategory
    let text: String
    /// 4つの選択肢
    let choices: [String]
    /// 正解の選択肢のインデックス（0〜3）
    let answerIndex: Int
    /// 解説（なぜ正解か、他の選択肢がなぜ違うかを含む）
    let explanation: String
}
