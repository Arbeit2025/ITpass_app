# ITpass_app 1.0 — App Store 初回提出パケット

2026年12月10日時点の草案。対象はバンドルID `com.arbeit.itpass`（iOS 17以降、iPhone・iPad）の予定。ストア登録・アップロード・提出・公開・録画・実機検証はこの文書では行っていない。提出候補ビルドを決めたら、文言と動画をそのビルドに合わせる。

## 日本語ストア情報（案）

| 項目 | 入力案 |
| --- | --- |
| アプリ名 | ITパスポート対策ドリル |
| サブタイトル | オリジナル300問と解説で一問一答 |
| 主言語・カテゴリ | 日本語／教育 |
| キーワード | 資格勉強,試験対策,一問一答,四択クイズ,間違い復習,情報技術 |
| 配信設定 | 日本を初回候補にする。無料・広告なし・アプリ内課金なし。審査承認と実際の公開を分けるため手動リリースを候補にする |
| 著作権表示 | 権利を持つ開発者の正式名と年を確認して入力 |
| サポートURL | **未確定**。ログイン不要の公開HTTPSページを用意し、アプリ名と実際に連絡できる承認済みの問い合わせ先を掲載 |
| プライバシーポリシーURL | **未確定**。ログイン不要の公開HTTPSページを用意し、ストアの App Privacy とアプリ内からの両方で開けるようにする |

説明文：

> ITパスポート試験の基礎を、解説付きのオリジナル問題300問で学べる非公式の対策アプリです。ストラテジ系、マネジメント系、テクノロジ系を各100問収録しています。
>
> 1問解くごとに正誤と解説を確認できます。分野別・ランダムの演習に取り組んだり、チェックした問題や、直近で間違えた問題を復習したりできます。分野別の正答率で、次に復習する分野を選べます。
>
> アカウント登録は不要です。問題、学習履歴、チェックは端末内にあり、演習はオフラインで利用できます。
>
> 収録問題はIPA（情報処理推進機構）の公式過去問ではありません。本アプリはIPAの公式・公認アプリではなく、演習の正答率は本試験の評価点や合否を示しません。

### 登録前に埋めるもの

- サポートページとプライバシーポリシーは同じサイトでも可。ページごとに公開HTTPSのリンクを確定し、プライベートブラウズと実機から開けることを確認する。非公開リポジトリでは代用しない。個人のメール・電話・住所は公開用に承認されたものだけを使う。非公開の審査連絡先は別欄。
- プライバシーポリシーは対象アプリと運営者、端末内で保存するデータ（回答履歴・正誤・チェック）、利用目的、学習記録のリセット方法、問い合わせ先を明記する。サポートへの問い合わせでやり取りする情報がある場合は、アプリの学習データと区別して説明する。送信・計測・広告・SDKがないことを提出候補ビルドで確認してから「データ収集なし」を選択する。端末内保存の説明と `PrivacyInfo.xcprivacy` の同梱確認は別々に行う。
- [IPAの2027年度見直し案内](https://www.ipa.go.jp/shiken/minaoshi/index.html)では分野の再編が予定されている。現行の3分野・300問で「2027年版」「最新制度完全対応」「本試験と同じ」などはうたわない。提出日と掲載期間に合わせて公式シラバスと問題・説明を見直す。演習正答率と、実試験の[評価点による合格基準](https://www3.jitec.ipa.go.jp/JitesCbt/html/about/range.html)を混同しない。

## App Review Information → Notes（英文案）

`{{...}}` は未確定の作業用プレースホルダー。提出前に録画・ビルドで確認した値へ置き換える。特に5〜7の記載は配信設定・権利確認・課金設定と照合する。

> Hello App Review,
>
> 1. **Real-device demonstration:** {{verified reviewer-accessible recording link or supported attachment name}}. Recorded on {{physical device model}} running {{latest applicable public OS at submission}} using version 1.0, build {{build number}}. It starts from the Home Screen app icon and shows a practice question, answer feedback and explanation, bookmarking, reviewing missed questions, and reopening the app to see saved progress.
> 2. **Purpose and audience:** This is an independent Japanese-language study app for learners preparing for the IT Passport Examination. It contains 300 practice questions across three topic areas (100 per area), with explanations and review modes. Practice results do not represent official exam scores or predict an exam pass.
> 3. **Access and steps:** No setup, sign-in, demo account, or sample files are required. On the home screen, select a topic and a 20-question set under “演習モード,” choose an answer, then read the explanation shown below. Tap “チェック” to bookmark the question. Return to the home screen to open “チェック問題の復習” or “間違えた問題の復習” after bookmarking or answering incorrectly. “成績” shows practice accuracy by topic. Learning records are saved locally.
> 4. **Services and technology:** The core learning features run fully offline. Questions are bundled in the app. The app is built with SwiftUI and uses Apple’s on-device UserDefaults to save study progress and bookmarks. No server, external content provider, analytics/advertising SDK, or account system is used in this build.
> 5. **Regional differences:** The same Japanese interface, practice content, and features are used in all storefronts where the build is made available. No feature or content is enabled by region.
> 6. **Rights and credentials:** This is an independent study aid and is not affiliated with or endorsed by the exam administrator. The bundled questions and explanations were created for this app; they are not reprints of IPA exam questions. The exam name identifies the subject studied; the app does not use IPA’s logo or official character. {{After checking rights to all other included material, list any relevant third-party material and documentation here, or explicitly state that none requiring authorization is included.}}
> 7. **Purchases:** The app has no in-app purchases or subscriptions and no paid, ad-supported, or locked features. There is no user-generated content.
>
> Thank you.

現行コードとREADMEの情報に基づく案であり、全300問・アイコン・説明・依存関係の権利を証明したものではない。素材ごとの出典と利用条件を提出ビルドで確認し、必要な資料は審査員が開ける形で用意する。確認できない場合に「許諾不要」とは書かない。録画未作成の状態で「添付済み」と書かない。Appleの個別返信で使える添付と初回の審査メモ・添付欄は同一とは限らないので、初回画面で渡せる方法を確認し、リンクの場合は権限を実際にテストする。

## 画面収録：提出候補の実機で撮る

1. 最新の一般公開OSを入れた実機に**提出対象と同じ**TestFlightビルドを入れる。モデル・OS・ビルド番号を記録。有効なスクリーン収録設定にし、個人通知や個人情報が映らないようにする。
2. ホーム画面の青地・白文字のアイコンをタップして起動。初期画面→成績→演習モードを見せ、分野別演習を選び、20問のセットを一つ開く。
3. 1問を意図的に間違え、正誤表示と「解説」が読めるところまで映す。「チェック」を押し、「チェック済み」を確認。必要なら次の問題も1つ解く。
4. ホームに戻って「チェック問題の復習」を開く。続けて「間違えた問題の復習」を開き、対象問題を見せる。復習で正解すると直近の結果が更新されるので、保存の確認が終わるまで意図的に間違えた問題を正解し直さない。結果画面を撮るときは、対象が1問の復習を1問終えて「結果を見る」を押す。
5. ホームの分野別成績を映す。アプリを終了して同じアイコンから開き直し、履歴・チェック・間違いの件数が残ることを示す。別の実機確認で、記録のリセットとプライバシーリンクも確認。
6. 共有前に動画を通して再生し、起動・文字・解説・保存の箇所が映ること、通知等が入っていないこと、アクセス方法が機能することを確認する。iPadも対応のままなら、iPad実機で表示と同機能を確認する。

## ストア画像と提出直前の確認

- **画面例**：①四択と解説 ②分野別の成績と演習モード ③チェック／間違いの復習。提出対象ビルドで撮り、タイトルだけの画像や参考にした他社アプリの素材、ホーム画面の審査録画をストアのスクリーンショットに流用しない。
- [Appleのスクリーンショット仕様](https://developer.apple.com/jp/help/app-store-connect/reference/app-information/screenshot-specifications/)とアップロード画面でiPhoneの寸法を確認し、iPad対応の場合は13インチ用も用意。2027年4月以降に出す場合はiPhone Duo用が必要か申請画面と[Appleの案内](https://developer.apple.com/jp/news/?id=kkphp5qo)を再確認する。審査用録画は非公開の動作証拠で、公開用Appプレビューとは別。
- バンドルIDとアプリ名の利用可否、提出候補ビルドの署名・対象デバイス・アイコン、通信・課金・プライバシーマニフェスト、アプリ内プライバシーリンク、公式を装わない説明を確認する。2027年4月以降のアップロードには[Apple指定のiOS 27 SDK以降](https://developer.apple.com/app-store/submitting/)が必要。SDKと動作対象iOSは別。
- 7項目メモ、録画の添付／アクセス、スクリーンショット、サポート・プライバシーURL、審査連絡先、年齢区分・配信範囲を確認してから提出する。Appleから追加依頼が来たら、対象ビルドの審査スレッドで返信し、Appleの指示に従って Notes も更新する。返信、再提出、承認、公開を別々に記録する。

## 公開ページ用の日本語本文（案・未公開）

公開前に `{{...}}` を確認済みの値で置き換え、提出するビルドと照合する。プライバシーとサポートは別URLとし、どちらもログインなしで開けることを確認する。公開先と問い合わせ先は未承認のため、この文書に個人の連絡先は含めない。

### プライバシーポリシー

**対象アプリ：** ITパスポート対策ドリル（iOS／iPadOS）  
**運営者：** {{公開する運営者名}}  
**施行日：** {{公開日}}

本アプリはアカウント登録を求めません。演習問題はアプリに含まれ、演習機能はオフラインで利用できます。

本アプリは、回答履歴、直近の正誤、チェックした問題をお使いの端末内に保存します。これらは分野別成績の表示と問題の復習に使い、アプリから運営者のサーバーや広告・分析事業者には送信しません。この版には広告、トラッキング、アプリ内課金はありません。

端末内の学習記録は、ホーム画面の「学習記録をリセット」から削除できます。この操作で正誤の記録とチェックが消えます。

サポートにお問い合わせいただいた場合は、返信先やお問い合わせ内容を、調査・返信・サポート対応に必要な範囲で利用します。お問い合わせに関する情報は、アプリ内の学習記録とは別です。

本ポリシーに関するお問い合わせは、{{公開サポートURL}} に記載の窓口へご連絡ください。

### サポート

**ITパスポート対策ドリル サポート**

操作方法、不具合、問題・解説の内容については、{{公開用のサポートメールアドレスまたは確認済み問い合わせフォーム}} へお問い合わせください。運営者は {{公開する運営者名}} です。

不具合のご連絡には、差し支えない範囲で、アプリのバージョン、端末の機種、OSのバージョン、発生した画面と操作手順を添えてください。問題や解説については、対象の分野と問題文の冒頭をお知らせください。パスワード、認証コードなどは送らないでください。

**学習記録を消すには：** ホーム画面の「学習記録をリセット」を選んでください。この操作で正誤の記録とチェックが消えます。

本アプリは独立した学習用アプリです。試験の受験手続きや公式の合格基準は、[IPAの試験案内](https://www.ipa.go.jp/shiken/kubun/ip.html)をご確認ください。アプリのデータの取り扱いは、{{公開プライバシーポリシーURL}} をご覧ください。

参照：[Appleの入力項目](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)、[App Reviewガイドライン](https://developer.apple.com/jp/app-store/review/guidelines/)、[App Privacyの管理](https://developer.apple.com/help/app-store-connect/manage-app-information/manage-app-privacy/)、[IPAの試験概要](https://www.ipa.go.jp/shiken/kubun/ip.html)。
