# App Store 申請の文面（MATOPE 1.0）

プライバシーポリシー、App Store Connect（ASC）の「Appのプライバシー」回答、App内課金の表示名と説明文、ポリシーを載せる場所の案をまとめたものです。すべて下書きで、公開・申請・設定変更はまだしていません。

- ポリシー本文：`docs/privacy-policy.en.md`（英語・審査用の本命）、`docs/privacy-policy.ja.md`（日本語）
- 確認した時点のコード：main `1a93bc5`（2026-12-20）

---

## 1. コードで確かめたこと

| 項目 | コードの状態 | 根拠 |
|---|---|---|
| アカウント・自前サーバー | なし。通信するのは Google の広告SDKと Apple の StoreKit だけ | `URLSession` などの自前通信なし |
| 端末内の保存 | お気に入り、見た語、最後に見た語、表示順、読み上げ速度、各種設定、起動回数、初回起動日、評価ダイアログを出した版、リワード視聴回数、無料解放の日数 | `Services/UserLibraryStore.swift`（UserDefaults） |
| 広告 | AdMob のバナー（画面下、購入者には出さない）とリワード動画（押したときだけ、見終わると10語解放） | `monetization.json` の `banner` / `rewarded`、`Views/Components/AdBannerBar.swift`、`Services/RewardedAdService.swift` |
| 広告SDK | Google Mobile Ads 13.x、User Messaging Platform 3.x（SPM） | `project.pbxproj` |
| AdMob ID | アプリID `ca-app-pub-4859622277330192~4416226764`、バナー `…/3161332338`、リワード `…/4310762473`。どちらも `useTestAds: false`（Release は本番広告） | ビルド設定 `ADMOB_APP_ID`、`monetization.json` |
| 起動時の順番 | UMP（法律で必要な地域だけ）→ ATT（1回）→ SDK開始 → 読み込み | `RewardedAdService.prepare` |
| ATT の文言 | 「Your choice decides whether the ads in MATOPE can be personalised. MATOPE works the same either way.」 | `INFOPLIST_KEY_NSUserTrackingUsageDescription` |
| 写真 | 「Save Image」を押したときだけ追加のみ（`.addOnly`）で保存 | `Services/ShareImageService.swift` |
| 読み上げ | 端末内の iOS 音声（AVSpeechSynthesizer）。音声ファイルがあればそれを再生 | `Services/PronunciationService.swift` |
| お問い合わせ | メールアプリを開くだけ。件名・本文に版・機種・iOS版を自動で入れる | `Models/AppInfo.swift` の `contactMail` |
| 課金 | StoreKit 2、非消耗型。購入の確認は端末内 | `Services/PurchaseManager.swift` |
| 収録語 | 200語（1〜100語目は無料、101〜200語目は `vol2`） | `onomatopoeia.json` |
| この版で表示される課金商品 | **100語パックだけ**。500語パックは201語目以降が入るまで自動で非表示、永久全解放は `enabled: false`、Plus は `subscriptionsEnabled: false` | `monetization.json`、`AppModel.offersSomething` |
| プライバシーマニフェスト | アプリ本体は「トラッキングなし・収集なし・UserDefaults（CA92.1）」。広告の分は Google SDK 側のマニフェストが受け持つ | `MATOPE/PrivacyInfo.xcprivacy` |

### 申請前に直したほうがよい点（未修正）

1. **設定画面の文言**：「Your Data」の下に「Everything stays on this iPhone. There's no account and nothing is uploaded.」とあります（`Views/SettingsView.swift`）。広告で Google に情報が送られるので「nothing is uploaded」は事実と違い、プライバシーの回答とも食い違います。案：「Your favorites and history stay on this iPhone. There's no account. Ads are provided by Google; see the Privacy Policy.」
2. **課金商品の説明「each with its own artwork」**：101〜200語目のうち 00161〜00200 のイラストはまだなく、共通の仮の絵が出ます。イラストがそろうまでは「design」と書くほうが安全です（下の4章の案はそうしています）。
3. **`docs/MONETIZATION.md` の審査メモの案**が「広告はリワード動画のみ」のままでした。バナーが入ったので、この文書の5章の文面に差し替えました（このコミットで直しています）。

---

## 2. 本人が埋める項目

| 印 | 何を書くか | メモ |
|---|---|---|
| `[[OPERATOR NAME]]` / `[[運営者名]]` | 提供者の名前。個人なら本名、屋号を使うなら屋号 | App Store の「販売元」に出る名前と合わせると自然 |
| `[[SUPPORT EMAIL]]` / `[[お問い合わせ用メールアドレス]]` | 問い合わせ先のメール | `app.json` の `supportEmail` にも同じものを |
| `[[EFFECTIVE DATE]]` / `[[施行日]]` | 公開する日 | |
| `[[OPTIONAL: postal address]]` / `[[任意：住所]]` | 住所 | 書かなくても審査は通るのが普通。載せるかはご判断を |
| `[[OPTIONAL: retention period]]` / `[[任意：保存期間]]` | 問い合わせメールを何か月で消すか | 書かないなら行ごと消す |

ほかにアプリ側で入れるもの（`MATOPE/Resources/Data/app.json`）：`supportEmail`、`privacyPolicyURL`（公開したページのURL）、公開後に `appStoreID`。

---

## 3. ASC「Appのプライバシー」回答案

Google の案内（[App Store data disclosure](https://developers.google.com/admob/ios/privacy/data-disclosure)）と、上のコードの確認にもとづきます。アプリ本体は何も集めないので、回答はほぼ Google Mobile Ads SDK の分です。迷うところは「多めに申告する」側に寄せています（少なく申告すると審査で問題になりやすく、多めは問題になりにくいため）。

**最初の質問「このAppからデータを収集していますか？」→ はい**

| データの種類（ASC の表記） | 収集 | 用途（ASC の選択肢） | ユーザーに紐づく | トラッキングに使用 |
|---|---|---|---|---|
| 位置情報 › おおよその場所（Coarse Location） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| ID › デバイスID（Device ID） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 使用状況データ › 製品の操作（Product Interaction） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 使用状況データ › 広告データ（Advertising Data） | はい | サードパーティ広告、アナリティクス | いいえ | はい |
| 診断 › クラッシュデータ（Crash Data） | はい | アナリティクス、Appの機能 | いいえ | いいえ |
| 診断 › パフォーマンスデータ（Performance Data） | はい | サードパーティ広告、アナリティクス | いいえ | いいえ |
| 診断 › その他の診断データ（Other Diagnostic Data） | はい | サードパーティ広告、アナリティクス | いいえ | いいえ |

上の表にないもの（連絡先、健康、金融情報、正確な位置、連絡先リスト、ユーザーコンテンツ、閲覧履歴、検索履歴、購入履歴、機密情報など）は「収集しない」。

補足：
- **トラッキング「はい」の理由**：ATT で許可を取り、許可されれば広告識別子を他社のデータと合わせた広告に使えるため。ATT を出すアプリでトラッキング「なし」と答えると食い違いになります。最低限「デバイスID」は「はい」が必須で、残り3つは安全側に寄せた回答です。
- **「ユーザーに紐づく」を「いいえ」にした理由**：MATOPE にはアカウントがなく、運営者は利用者の身元と結びつけません。Google の案内は性能データについて user-associated と書いているので、気になるなら「パフォーマンスデータ」だけ「はい」にしても差し支えありません。
- **購入履歴**：購入は Apple が処理し、確認は端末内だけなので「収集しない」。
- **お問い合わせメール**：利用者が自分で送る任意のメールで、Apple の「任意の開示」の条件（たまに・任意・送信時に本人が分かる）に当てはまるので申告しない、で通常は問題ありません。気になるなら「連絡先情報 › メールアドレス」を「Appの機能」「紐づく：はい」「トラッキング：いいえ」で足してください。
- **確かめ方**：Xcode で Archive したあと、Organizer でアーカイブを右クリック →「Generate Privacy Report」を出すと、Google SDK のマニフェストが申告している種類の一覧が PDF で出ます。上の表と比べて、足りない種類があれば足してください。
- **年齢区分の質問**：広告が入っているので、広告の項目は「あり」で答える。

---

## 4. App内課金の表示名と説明文

ASC の文字数の上限：表示名 30文字、説明 45文字（どちらも各言語ごと）。審査用のスクリーンショット（課金画面）と審査メモも商品ごとに要ります。

### 4-1. 100語パック（この版で申請するもの）

- 製品ID：`com.benkeicreate.matope.vol2`
- 種類：非消耗型
- 参照名（ASC内だけ）：`100 More Words (vol2)`
- 価格：$0.99 予定（日本は ¥160 あたりの価格帯）

| 言語 | 表示名 | 説明 |
|---|---|---|
| 英語（米国） | 100 More Words | Words 101–200, each with its own design. |
| 日本語 | 100語パック | 101〜200語目を解放。一語ずつ違うデザイン。 |

文字数（表示名 / 説明）：英語 14 / 40、日本語 6 / 24。上限内です。

審査メモ（商品ごと）：
> Unlocks words 101–200 permanently. These words can also be unlocked for free over time (3 per day) or by watching optional reward videos. Tap the lock on any word from 101 onward, or Settings > More Words, to see the purchase screen. Restore Purchases is on the same screen and in Settings.

### 4-2. 500語パック（201語目以降を入れる版で）

- 製品ID：`com.benkeicreate.matope.words500.vol3to7`
- 種類：非消耗型
- 参照名：`500 More Words (vol3-7)`
- 価格：$3.99 予定
- **この版では語が入っていないのでアプリに出ません。** 1.0 と一緒に申請すると「アプリ内で見つからない」と言われることがあるので、201〜700語目を入れる版まで ASC で作らない（または作っても審査に出さない）のがおすすめです。

| 言語 | 表示名 | 説明 |
|---|---|---|
| 英語（米国） | 500 More Words | Words 201–700, each with its own design. |
| 日本語 | 500語パック | 201〜700語目を解放。一語ずつ違うデザイン。 |

### 4-3. あとでオンにするもの（参考）

| 製品ID | 英語 表示名 / 説明 | 日本語 表示名 / 説明 |
|---|---|---|
| `com.benkeicreate.matope.lifetime` | Every Word, Forever / Unlock every word, including future updates. | すべての語を永久に / 今後追加される語も含めて、すべて解放。 |
| `com.benkeicreate.matope.plus.monthly` | MATOPE Plus Monthly / Every word while your subscription is active. | MATOPE Plus 月額 / 購読中はすべての語を見られます。 |
| `com.benkeicreate.matope.plus.yearly` | MATOPE Plus Yearly / Every word while your subscription is active. | MATOPE Plus 年額 / 購読中はすべての語を見られます。 |

サブスクをオンにするときは、App Store の説明文の最後に利用規約（Apple 標準 EULA）とプライバシーポリシーのリンクを入れるのが審査の条件です。

### 4-4. アプリ内の文言との関係

課金画面は `monetization.json` の `headline` / `detail` を優先して表示し、なければ ASC の表示名・説明を使います。今の `detail` は「Words 101 to 200, each with its own artwork.」なので、1章の2に合わせて「design」にそろえるなら `monetization.json` と `MATOPE.storekit` も同じ文に直します（未修正）。

---

## 5. 審査メモ（App Review Information › Notes）の案

> MATOPE is a viewing app for Japanese onomatopoeia (sound and mimetic words) with original artwork and pronunciation.
>
> - No account or sign-in is required.
> - Words 1–100 are free. Words 101–200 can be unlocked free over time (3 per day), by watching an optional reward video (10 words per video, only when the user taps "Watch a Video"), or with the "100 More Words" in-app purchase.
> - A banner ad is shown at the bottom of the viewer. It is removed for anyone who has made a purchase.
> - Ads are served by Google AdMob. Google's consent message (UMP) appears where required by law, followed by the App Tracking Transparency prompt. Ad privacy settings are in Settings > Privacy.
> - Restore Purchases is available on the purchase screen and in Settings.

---

## 6. ポリシーを載せる場所の案（まだ何もしていません）

| 案 | URLの例 | よい点 | 気をつける点 |
|---|---|---|---|
| **A. GitHub Pages のユーザーサイト（おすすめ）** | `https://ben-kei-create.github.io/matope/privacy/` | 無料。リポジトリ `Ben-Kei-create.github.io` を公開で作るだけ。サイトの直下に **app-ads.txt** も置ける（AdMob が推奨、マーケティングURLと同じドメインが条件） | 新しい公開リポジトリが1つ増える |
| B. このリポジトリ（matope）の GitHub Pages | `https://ben-kei-create.github.io/matope/privacy-policy.en` | リポジトリは公開なのでそのまま使える | `docs/` から公開すると、日本語の作業メモ（MONETIZATION.md など）も一緒に公開ページになる。app-ads.txt はドメイン直下に置けない |
| C. 持っている独自ドメインのサイト | 例 `https://（ドメイン）/matope/privacy` | 見た目を自由にできる。app-ads.txt も置ける | 本業のブログなどと同じドメインにするかは好みで |
| D. Notion の公開ページ | `https://（ワークスペース）.notion.site/...` | すぐ作れる | app-ads.txt を置けない。表示が遅いことがある |

A にする場合の流れ（本人の作業）：
1. GitHub で公開リポジトリ `Ben-Kei-create.github.io` を作る
2. `matope/privacy/index.md` に英語版、`matope/privacy/ja/index.md` に日本語版を置く（埋めた後のもの）
3. 直下に `app-ads.txt`（中身は AdMob の「app-ads.txt」画面に出る1行）
4. Settings › Pages で公開されたら、URL を `app.json` の `privacyPolicyURL`、ASC の「プライバシーポリシーURL」、AdMob の GDPR メッセージ設定に入れる
5. ASC の「マーケティングURL」を `https://ben-kei-create.github.io/` にすると、app-ads.txt の確認が通る

言っていただければ、ページ用のファイル一式（index.md と app-ads.txt の置き場所）をこちらで用意します。リポジトリ作成と公開はご本人の操作です。
